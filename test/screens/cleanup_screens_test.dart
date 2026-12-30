import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:pickfew/l10n/app_localizations.dart';
import 'package:pickfew/models/media_item.dart';
import 'package:pickfew/screens/duplicates_screen.dart';
import 'package:pickfew/screens/swipe_screen.dart';
import 'package:pickfew/services/asset_store.dart';
import 'package:pickfew/services/category_scanner.dart';
import 'package:pickfew/services/duplicate_detector_service.dart';
import 'package:pickfew/theme/app_colors.dart';
import 'package:pickfew/widgets/asset_thumbnail.dart';
import 'package:pickfew/widgets/media_card.dart';

final _png = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0xF8,
  0xFF,
  0xFF,
  0x3F,
  0x00,
  0x05,
  0xFE,
  0x02,
  0xFE,
  0xA7,
  0x35,
  0x81,
  0x84,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

MediaItem _photo(String id) => MediaItem.fromAsset(
  AssetEntity(id: id, typeInt: 1, width: 3000, height: 4000),
);

class FakeScanner extends CategoryScanner {
  FakeScanner(this.groups)
    : super(store: AssetStore(), requestPermission: () async => true);

  List<DuplicateGroup> groups;

  @override
  List<DuplicateGroup> duplicateGroups() => groups;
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
  home: home,
);

void _phone(WidgetTester tester, {double dpr = 1}) {
  tester.view.physicalSize = Size(360 * dpr, 780 * dpr);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(ThumbnailMemoryCache.instance.clear);

  testWidgets('duplicates screen is light and fits 360 px', (tester) async {
    _phone(tester);
    final group = DuplicateGroup(
      items: [_photo('a'), _photo('b'), _photo('c')],
    );
    await tester.pumpWidget(
      _app(DuplicatesScreen(scanner: FakeScanner([group]))),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, AppColors.background);
    expect(find.byType(AssetThumbnail), findsNWidgets(3));

    final card = tester
        .widgetList<Container>(find.byType(Container))
        .where(
          (c) => (c.decoration as BoxDecoration?)?.color == AppColors.surface,
        );
    expect(card, isNotEmpty);
  });

  testWidgets('duplicates screen shows the store right away and follows the '
      'queue live', (tester) async {
    _phone(tester);
    final scanner = FakeScanner([
      DuplicateGroup(items: [_photo('a'), _photo('b')]),
    ]);
    addTearDown(scanner.dispose);
    scanner.scanProgress.value = (done: 3, total: 10, paused: false);
    await tester.pumpWidget(_app(DuplicatesScreen(scanner: scanner)));
    await tester.pump();

    expect(find.byType(AssetThumbnail), findsNWidgets(2));
    expect(find.text('Analisando sua galeria · 3 de 10'), findsOneWidget);

    scanner.groups = [
      ...scanner.groups,
      DuplicateGroup(items: [_photo('c'), _photo('d'), _photo('e')]),
    ];
    scanner.summaries.value = {};
    scanner.scanProgress.value = null;
    await tester.pump();

    expect(find.byType(AssetThumbnail), findsNWidgets(5));
    expect(find.textContaining('Analisando sua galeria'), findsNothing);
  });

  testWidgets('duplicates thumbnails select and show the delete action', (
    tester,
  ) async {
    _phone(tester);
    final group = DuplicateGroup(items: [_photo('a'), _photo('b')]);
    await tester.pumpWidget(
      _app(DuplicatesScreen(scanner: FakeScanner([group]))),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.check_circle), findsNothing);
    await tester.tap(find.byType(AssetThumbnail).last);
    await tester.pump();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.delete), findsOneWidget);
  });

  testWidgets('swipe screen fits 360 px with the light theme', (tester) async {
    _phone(tester);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.fluttercandies/photo_manager'),
          (call) async => call.method == 'requestPermissionExtend' ? 0 : null,
        );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('com.fluttercandies/photo_manager'),
            null,
          ),
    );
    await tester.pumpWidget(_app(const SwipeScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, AppColors.background);
    expect(find.text('Acesso às fotos'), findsOneWidget);
  });

  testWidgets('media card asks for its display box times pixel ratio', (
    tester,
  ) async {
    _phone(tester, dpr: 2);
    ThumbnailMemoryCache.instance.put(
      ThumbnailMemoryCache.keyFor('card', 720, 1200),
      _png,
    );
    await tester.pumpWidget(
      _app(
        MediaCard(
          mediaItem: _photo('card'),
          boxSize: const Size(360, 600),
          isFrontCard: true,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(ThumbnailPlaceholder), findsNothing);
  });
}
