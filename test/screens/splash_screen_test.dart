import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pickfew/l10n/app_localizations.dart';
import 'package:pickfew/screens/splash_screen.dart';

void main() {
  testWidgets('navigates to next after the animation', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SplashScreen(next: (_) => const Text('home')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('skips the animation when animations are disabled', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SplashScreen(next: (_) => const Text('home')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('shows the Pickfew wordmark', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SplashScreen(next: (_) => const Text('home')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('Pickfew'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('bloom covers every corner and the stack scales with width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SplashScreen(next: (_) => const Text('home')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<BloomPainter>()
        .single;
    final corners = [
      const Offset(0, 0),
      const Offset(402, 0),
      const Offset(0, 874),
      const Offset(402, 874),
    ];
    final farthestDistance = corners
        .map((c) => (c - painter.center).distance)
        .reduce((a, b) => a > b ? a : b);
    expect(painter.radius, greaterThanOrEqualTo(farthestDistance));
    expect(
      tester.getSize(find.byKey(const Key('splashStack'))).width,
      closeTo(402 * 0.52, 0.01),
    );
    expect(
      (tester.getCenter(find.byKey(const Key('splashStack'))) - painter.center)
          .distance,
      lessThan(0.01),
    );
    await tester.pumpAndSettle();
  });
}
