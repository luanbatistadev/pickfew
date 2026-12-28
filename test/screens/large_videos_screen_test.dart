import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:swipe/l10n/app_localizations.dart';
import 'package:swipe/models/media_item.dart';
import 'package:swipe/screens/large_videos_screen.dart';

const _mb = 1024 * 1024;

MediaItem _video(String id, int seconds) => MediaItem.fromAsset(
  AssetEntity(id: id, typeInt: 2, width: 1920, height: 1080, duration: seconds),
);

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

Future<void> _pump(
  WidgetTester tester,
  List<MediaItem> items,
  Map<String, int> sizes, {
  Future<Map<String, int>> Function(List<String>)? sizesOf,
  Future<List<MediaItem>> Function()? load,
}) async {
  await tester.pumpWidget(
    _app(
      LargeVideosScreen(
        load: load ?? () async => items,
        sizesOf: sizesOf ?? (ids) async => sizes,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows duration and size and starts with nothing selected', (
    tester,
  ) async {
    await _pump(
      tester,
      [_video('a', 65), _video('b', 3725)],
      {'a': 150 * _mb, 'b': 2048 * _mb},
    );

    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('62:05'), findsOneWidget);
    expect(find.text('150.0 MB'), findsOneWidget);
    expect(find.text('2.0 GB'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNothing);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('selection updates the bottom button label', (tester) async {
    await _pump(
      tester,
      [_video('a', 65), _video('b', 90)],
      {'a': 150 * _mb, 'b': 250 * _mb},
    );

    await tester.tap(find.text('01:05'));
    await tester.pump();
    expect(find.text('1 vídeo, 150.0 MB'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );

    await tester.tap(find.text('01:30'));
    await tester.pump();
    expect(find.text('2 vídeos, 400.0 MB'), findsOneWidget);

    await tester.tap(find.byType(LargeVideoCell).last);
    await tester.pump();
    expect(find.text('1 vídeo, 150.0 MB'), findsOneWidget);
  });

  testWidgets('empty list shows allClean', (tester) async {
    await _pump(tester, [], {});
    expect(find.text('Tudo limpo por aqui'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('throwing load shows the empty state', (tester) async {
    await _pump(tester, [], {}, load: () async => throw StateError('x'));
    expect(find.text('Tudo limpo por aqui'), findsOneWidget);
  });

  testWidgets('throwing sizesOf still shows the grid', (tester) async {
    await _pump(
      tester,
      [_video('a', 65)],
      {},
      sizesOf: (_) async => throw StateError('x'),
    );
    expect(find.text('01:05'), findsOneWidget);
    expect(find.byType(LargeVideoCell), findsOneWidget);
  });

  testWidgets('missing size hides the size badge', (tester) async {
    await _pump(tester, [_video('a', 65)], {});
    expect(find.text('0 B'), findsNothing);
  });

  testWidgets('no overflow at 360 px wide', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(
      tester,
      [for (var i = 0; i < 9; i++) _video('v$i', 3725)],
      {for (var i = 0; i < 9; i++) 'v$i': 2048 * _mb},
    );
    await tester.tap(find.text('62:05').first);
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
