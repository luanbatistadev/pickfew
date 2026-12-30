import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pickfew/l10n/app_localizations.dart';
import 'package:pickfew/screens/paywall_screen.dart';
import 'package:pickfew/services/analytics.dart';
import 'package:pickfew/services/delete_quota.dart';
import 'package:pickfew/store/pro_store.dart';
import 'package:pickfew/widgets/delete_limit_sheet.dart';

const _photos = MethodChannel('com.fluttercandies/photo_manager');

List<String> _ids(int count) => [for (var i = 0; i < count; i++) 'id$i'];

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('pt'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final deleteCalls = <List<String>>[];

  final events = <(String, Map<String, Object>)>[];

  setUp(() {
    events.clear();
    Analytics.sink = (name, params) async => events.add((name, params));
    SharedPreferences.setMockInitialValues({});
    ProStore().isPro.value = false;
    deleteCalls.clear();
    messenger.setMockMethodCallHandler(_photos, (call) async {
      if (call.method != 'deleteWithIds') return null;
      final ids = ((call.arguments as Map)['ids'] as List).cast<String>();
      deleteCalls.add(ids);
      return ids;
    });
  });

  tearDown(() {
    Analytics.sink = (name, params) async {};
    messenger.setMockMethodCallHandler(_photos, null);
    ProStore().isPro.value = false;
  });

  Future<Set<String>? Function()> pumpGate(
    WidgetTester tester,
    List<String> ids,
  ) async {
    Set<String>? result;
    var done = false;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await deleteWithinLimit(
                context,
                ids,
                bytes: 2048,
                category: DeleteCategory.review,
              );
              done = true;
            },
            child: const Text('go'),
          ),
        ),
      ),
    );
    return () => done ? result : null;
  }

  testWidgets('deletes without the sheet while within the daily limit', (
    tester,
  ) async {
    final result = await pumpGate(tester, _ids(freeDeletesPerDay));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.byType(DeleteLimitSheet), findsNothing);
    expect(result(), hasLength(freeDeletesPerDay));
    expect(await const DeleteQuota().remaining(), 0);
  });

  testWidgets('over the limit shows the sheet and Apagar so N deletes N', (
    tester,
  ) async {
    await const DeleteQuota().record(5);
    final result = await pumpGate(tester, _ids(40));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.byType(DeleteLimitSheet), findsOneWidget);
    expect(find.text('Você já escolheu'), findsOneWidget);
    expect(find.text('40 itens · 2.0 KB'), findsOneWidget);
    expect(deleteCalls, isEmpty);

    await tester.tap(find.text('Apagar só 10 hoje'));
    await tester.pumpAndSettle();

    expect(deleteCalls.single, _ids(10));
    expect(events.map((e) => e.$1), contains('limit_hit'));
    expect(events.firstWhere((e) => e.$1 == 'limit_hit').$2, {
      'selected': 40,
      'left': 10,
    });
    expect(events.firstWhere((e) => e.$1 == 'delete_done').$2, {
      'category': 'review',
      'count': 10,
      'bytes': 512,
    });
    expect(result(), _ids(10).toSet());
    expect(await const DeleteQuota().remaining(), 0);
  });

  testWidgets('dismissing the sheet deletes nothing', (tester) async {
    await const DeleteQuota().record(freeDeletesPerDay);
    final result = await pumpGate(tester, _ids(3));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Apagar só'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(deleteCalls, isEmpty);
    expect(result(), isEmpty);
  });

  testWidgets('PRO skips the gate and does not use the quota', (tester) async {
    ProStore().isPro.value = true;
    await const DeleteQuota().record(freeDeletesPerDay);
    final result = await pumpGate(tester, _ids(40));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.byType(DeleteLimitSheet), findsNothing);
    expect(result(), hasLength(40));
  });

  testWidgets('unlocking PRO from the sheet continues the full delete', (
    tester,
  ) async {
    await const DeleteQuota().record(freeDeletesPerDay);
    final result = await pumpGate(tester, _ids(20));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Liberar com o PRO'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallScreen), findsOneWidget);

    ProStore().isPro.value = true;
    await tester.tap(find.byKey(const Key('paywall-close')));
    await tester.pumpAndSettle();

    expect(find.byType(DeleteLimitSheet), findsNothing);
    expect(deleteCalls.single, _ids(20));
    expect(result(), hasLength(20));
  });

  group('paywall', () {
    Future<void> pumpPaywall(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showPaywall(context, source: PaywallSource.home),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('logs paywall_view with the source and paywall_close', (
      tester,
    ) async {
      await pumpPaywall(tester);
      await tester.pumpAndSettle();
      expect(events.single.$1, 'paywall_view');
      expect(events.single.$2, {'source': 'home'});

      await tester.tap(find.byKey(const Key('paywall-close')));
      await tester.pumpAndSettle();
      expect(events.last.$1, 'paywall_close');
      expect(events.last.$2, {'source': 'home'});
    });

    testWidgets('X is visible on the first frame and closes', (tester) async {
      await pumpPaywall(tester);
      final close = find.byKey(const Key('paywall-close'));
      expect(close, findsOneWidget);
      expect(tester.getSize(close), const Size(44, 44));

      await tester.pumpAndSettle();
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsNothing);
    });

    testWidgets('preselects annual and shows the fallback prices', (
      tester,
    ) async {
      await pumpPaywall(tester);
      await tester.pumpAndSettle();

      expect(find.text('MELHOR VALOR'), findsOneWidget);
      expect(find.text('R\$\u00a099,90 por ano'), findsOneWidget);
      expect(find.text('R\$\u00a01,92'), findsOneWidget);
      expect(
        find.text('3 dias grátis, depois R\$\u00a014,90 por semana'),
        findsOneWidget,
      );
      expect(find.text('R\$\u00a014,90'), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const Key('plan-annual'))),
        containsSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(find.byKey(const Key('plan-weekly'))),
        containsSemantics(isSelected: false),
      );
    });

    testWidgets('Continuar without a key says it is not available yet', (
      tester,
    ) async {
      await pumpPaywall(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continuar'));
      await tester.pump();

      expect(
        find.text('A assinatura ainda não está disponível. Tente mais tarde.'),
        findsOneWidget,
      );
      expect(find.byType(PaywallScreen), findsOneWidget);
    });
  });
}
