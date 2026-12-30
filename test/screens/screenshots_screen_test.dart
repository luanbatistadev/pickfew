import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:pickfew/l10n/app_localizations.dart';
import 'package:pickfew/models/media_item.dart';
import 'package:pickfew/screens/screenshots_screen.dart';
import 'package:pickfew/services/asset_store.dart';
import 'package:pickfew/services/category_scanner.dart';
import 'package:pickfew/services/category_summary.dart';
import 'package:pickfew/services/screenshot_detector_service.dart';
import 'package:pickfew/widgets/image_viewer.dart';

const _mb = 1024 * 1024;

MediaItem _shot(String id) => MediaItem.fromAsset(
  AssetEntity(id: id, typeInt: 1, width: 1179, height: 2556),
);

class FakeScanner extends CategoryScanner {
  FakeScanner(this.groups)
    : super(store: AssetStore(), requestPermission: () async => true);

  Map<ScreenshotAge, ScreenshotGroup> groups;
  var reads = 0;

  @override
  Map<ScreenshotAge, ScreenshotGroup> screenshotGroups() {
    reads++;
    return groups;
  }

  @override
  int sizeOf(String id) => 2 * _mb;
}

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('pt'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: const TextScaler.linear(1.3)),
    child: child!,
  ),
  home: home,
);

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      ScreenshotsScreen(
        scanner: FakeScanner({
          ScreenshotAge.olderThan6Months: ScreenshotGroup(
            age: ScreenshotAge.olderThan6Months,
            items: [for (var i = 0; i < 7; i++) _shot('old$i')],
          ),
          ScreenshotAge.lastWeek: ScreenshotGroup(
            age: ScreenshotAge.lastWeek,
            items: [_shot('new0'), _shot('new1')],
          ),
        }),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('prints grid fits 360 pt with textScaler 1.3', (tester) async {
    await _pump(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('9 prints'), findsOneWidget);
    expect(find.text('18.0 MB'), findsOneWidget);
    expect(
      find.textContaining('Mais de 6 meses  7 · 14.0 MB', findRichText: true),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.fullscreen), findsNothing);
    final tile = tester.getSize(find.byType(PrintTile).first);
    expect(tile.height / tile.width, closeTo(16 / 9, 0.01));
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('tap selects and the delete button counts the selection', (
    tester,
  ) async {
    await _pump(tester);

    await tester.tap(find.byType(PrintTile).at(0));
    await tester.pump();
    expect(find.text('Apagar 1 print · 2.0 MB'), findsOneWidget);

    await tester.tap(find.byType(PrintTile).at(1));
    await tester.pump();
    expect(find.text('Apagar 2 prints · 4.0 MB'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Marcar todos').first);
    await tester.pump();
    expect(find.text('Apagar 7 prints · 14.0 MB'), findsOneWidget);
    expect(find.text('Desmarcar'), findsOneWidget);
  });

  testWidgets('long press opens the viewer', (tester) async {
    await _pump(tester);

    await tester.longPress(find.byType(PrintTile).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(ImageViewer), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('progress ticks only move the line, summary changes rebuild the '
      'lists', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scanner = FakeScanner({
      ScreenshotAge.lastWeek: ScreenshotGroup(
        age: ScreenshotAge.lastWeek,
        items: [_shot('a')],
      ),
    });
    addTearDown(scanner.dispose);
    scanner.scanProgress.value = (done: 0, total: 100, paused: false);
    await tester.pumpWidget(_app(ScreenshotsScreen(scanner: scanner)));
    await tester.pump();
    final readsAfterOpen = scanner.reads;

    for (var done = 1; done <= 50; done++) {
      scanner.scanProgress.value = (done: done, total: 100, paused: false);
      scanner.summaries.value = {...scanner.summaries.value};
      await tester.pump();
    }
    expect(scanner.reads, readsAfterOpen);
    expect(find.text('Analisando sua galeria · 50 de 100'), findsOneWidget);
    expect(find.byType(PrintTile), findsOneWidget);

    scanner.groups = {
      ScreenshotAge.lastWeek: ScreenshotGroup(
        age: ScreenshotAge.lastWeek,
        items: [_shot('a'), _shot('b')],
      ),
    };
    scanner.summaries.value = {
      CategoryId.screenshots: const CategorySummary(
        id: CategoryId.screenshots,
        count: 2,
        bytes: 4,
      ),
    };
    await tester.pump();
    expect(scanner.reads, readsAfterOpen + 1);
    expect(find.byType(PrintTile), findsNWidgets(2));

    scanner.scanProgress.value = null;
    await tester.pump();
    expect(scanner.reads, readsAfterOpen + 2);
    expect(find.textContaining('Analisando sua galeria'), findsNothing);
  });
}
