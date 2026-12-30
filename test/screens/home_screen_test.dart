import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pickfew/l10n/app_localizations.dart';
import 'package:pickfew/models/media_item.dart';
import 'package:pickfew/screens/home_screen.dart';
import 'package:pickfew/services/asset_store.dart';
import 'package:pickfew/services/category_scanner.dart';
import 'package:pickfew/services/category_summary.dart';
import 'package:pickfew/services/device_info_channel.dart';
import 'package:pickfew/services/kept_media_service.dart';
import 'package:pickfew/screens/on_this_day_viewer.dart';
import 'package:pickfew/widgets/delete_confirm_dialog.dart';
import 'package:pickfew/widgets/home/category_tile.dart';
import 'package:pickfew/widgets/home/on_this_day_strip.dart';
import 'package:pickfew/widgets/home/permission_card.dart';
import 'package:pickfew/widgets/home/review_card.dart';
import 'package:pickfew/widgets/home/storage_card.dart';

const _mb = 1024 * 1024;
const _gb = 1000 * 1000 * 1000;

class FakeDevice extends DeviceInfoChannel {
  FakeDevice({this.fails = false});

  final bool fails;
  int galleryCalls = 0;

  @override
  Future<DeviceStorage> storage() async {
    if (fails) throw StateError('storage');
    return const DeviceStorage(totalBytes: 256 * _gb, freeBytes: 58 * _gb);
  }

  @override
  Future<({int photoBytes, int videoBytes})> galleryBytes() async {
    galleryCalls++;
    if (fails) throw StateError('gallery');
    return (photoBytes: 90 * _gb, videoBytes: 50 * _gb);
  }

  @override
  Stream<ThermalLevel> thermalChanges() => const Stream.empty();
}

class FakeScanner extends CategoryScanner {
  FakeScanner({
    this.result = const {},
    this.denied = false,
    this.freeable = 0,
    this.freeableCloud = 0,
    this.request,
    this.progress,
    this.knowsFreeable = true,
  }) : super(
         device: FakeDevice(),
         store: AssetStore(),
         requestPermission: () async => true,
       );

  final Map<CategoryId, CategorySummary> result;
  final bool denied;
  final int freeable;
  final int freeableCloud;
  final ScanProgress? progress;
  final bool knowsFreeable;
  final Future<bool> Function()? request;
  final List<String> events = [];
  int starts = 0;
  int requests = 0;

  @override
  Future<bool> requestAccess() async {
    requests++;
    final granted = await (request ?? () async => true)();
    permissionDenied.value = !granted;
    return granted;
  }

  @override
  Future<void> start() async {
    starts++;
    events.add('start');
    permissionDenied.value = denied;
    if (denied) return;
    summaries.value = result;
    freeableBytes.value = freeable;
    freeableCloudBytes.value = freeableCloud;
    freeableKnown.value = knowsFreeable;
    scanProgress.value = progress;
  }

  @override
  Future<void> rescan(CategoryId id) async => events.add('rescan:${id.name}');

  @override
  void hold() => events.add('hold');

  @override
  void release() => events.add('release');

  final List<Set<String>> forgotten = [];

  @override
  void forget(Set<String> ids) => forgotten.add(ids);
}

CategorySummary _summary(CategoryId id, int count, int bytes) =>
    CategorySummary(
      id: id,
      count: count,
      bytes: bytes,
    );

final _full = {
  CategoryId.largeVideos: CategorySummary(
    id: CategoryId.largeVideos,
    count: 23,
    bytes: 6800 * _mb,
    coverAssetId: 'deleted-asset',
  ),
  CategoryId.duplicates: _summary(CategoryId.duplicates, 412, 3100 * _mb),
  CategoryId.screenshots: _summary(CategoryId.screenshots, 1204, 2200 * _mb),
  CategoryId.blurry: _summary(CategoryId.blurry, 189, 820 * _mb),
};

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

Future<FakeScanner> _pump(
  WidgetTester tester, {
  Map<CategoryId, CategorySummary> result = const {},
  bool denied = false,
  PermissionState permission = PermissionState.authorized,
  Future<PermissionState> Function()? permissionState,
  Future<bool> Function()? request,
  Map<String, Object> prefs = const {'homeTipSeen': true},
  FakeDevice? device,
  int freeable = 0,
  int freeableCloud = 0,
  ScanProgress? progress,
  bool knowsFreeable = true,
  Future<List<AssetEntity>> Function()? onThisDay,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  final scanner = FakeScanner(
    result: result,
    denied: denied,
    freeable: freeable,
    freeableCloud: freeableCloud,
    request: request,
    progress: progress,
    knowsFreeable: knowsFreeable,
  );
  addTearDown(scanner.dispose);
  await tester.pumpWidget(
    _app(
      HomeScreen(
        device: device ?? FakeDevice(),
        scanner: scanner,
        permissionState: permissionState ?? () async => permission,
        onThisDay: onThisDay ?? () async => const [],
      ),
    ),
  );
  await tester.pumpAndSettle();
  return scanner;
}

Finder _tile(CategoryId id, TileShape shape) => find.byWidgetPredicate(
  (widget) =>
      widget is CategoryTile &&
      widget.summary?.id == id &&
      widget.shape == shape,
);

void main() {
  testWidgets('biggest category gets the tall tile', (tester) async {
    await _pump(tester, result: _full);

    expect(_tile(CategoryId.largeVideos, TileShape.tall), findsOneWidget);
    expect(_tile(CategoryId.duplicates, TileShape.square), findsOneWidget);
    expect(_tile(CategoryId.screenshots, TileShape.square), findsOneWidget);
    expect(_tile(CategoryId.blurry, TileShape.wide), findsOneWidget);
    expect(find.text('Mais espaço'), findsOneWidget);
    expect(find.text('412 fotos · 3.0 GB'), findsOneWidget);
    expect(find.text('23 vídeos · 6.6 GB'), findsOneWidget);
  });

  testWidgets(
    'empty category shows Tudo limpo in the list and not in the bento',
    (tester) async {
      await _pump(
        tester,
        result: {
          ..._full,
          CategoryId.blurry: _summary(CategoryId.blurry, 0, 0),
        },
      );

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CategoryTile && widget.summary?.id == CategoryId.blurry,
        ),
        findsNothing,
      );
      await tester.scrollUntilVisible(find.text('Tudo limpo'), 200);
      expect(find.text('Outras'), findsOneWidget);
      expect(find.text('Borradas'), findsOneWidget);
      expect(find.text('Tudo limpo'), findsOneWidget);
    },
  );

  testWidgets('bento tiles keep square, tall and wide proportions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(440, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester, result: _full);

    final square = tester.getSize(
      _tile(CategoryId.duplicates, TileShape.square),
    );
    final tall = tester.getSize(_tile(CategoryId.largeVideos, TileShape.tall));
    final wide = tester.getSize(_tile(CategoryId.blurry, TileShape.wide));
    final gap =
        tester.getTopLeft(_tile(CategoryId.screenshots, TileShape.square)).dy -
        tester.getBottomLeft(_tile(CategoryId.duplicates, TileShape.square)).dy;

    expect(square.height, square.width);
    expect(tall.height, square.height * 2 + gap);
    expect(wide.height, square.height);
    expect(wide.width, square.width * 2 + gap);
  });

  testWidgets('free space line shows the deduplicated scanner total', (
    tester,
  ) async {
    const total = 9000 * _mb;
    await _pump(tester, result: _full, freeable: total);

    expect(find.text('Dá para liberar'), findsOneWidget);
    expect(find.text(MediaItem.formatSize(total)), findsOneWidget);
    expect(find.text('198 GB'), findsOneWidget);
    expect(find.text('de 256 GB'), findsOneWidget);
  });

  testWidgets('free space line splits iPhone and iCloud bytes', (tester) async {
    await _pump(
      tester,
      result: _full,
      freeable: 300 * _mb,
      freeableCloud: 2048 * _mb,
    );

    expect(find.text('300.0 MB no iPhone · 2.0 GB no iCloud'), findsOneWidget);
  });

  testWidgets('free space line shows only iCloud when nothing is on the iPhone', (tester) async {
    await _pump(tester, result: _full, freeable: 0, freeableCloud: 2048 * _mb);

    expect(find.text('2.0 GB no iCloud'), findsOneWidget);
    expect(find.textContaining('no iPhone'), findsNothing);
  });

  testWidgets('category tiles show iPhone plus iCloud bytes', (tester) async {
    await _pump(
      tester,
      result: {
        CategoryId.blurry: CategorySummary(
          id: CategoryId.blurry,
          count: 3,
          bytes: 100 * _mb,
          cloudBytes: 200 * _mb,
        ),
      },
    );

    expect(find.text('3 fotos · 300.0 MB'), findsOneWidget);
  });

  testWidgets('scan progress shows while scanning and gives way to the '
      'freeable row', (tester) async {
    final scanner = await _pump(
      tester,
      result: _full,
      freeable: 300 * _mb,
      progress: (done: 40, total: 100, paused: false),
    );

    expect(find.text('Analisando sua galeria · 40 de 100'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Dá para liberar'), findsNothing);

    scanner.scanProgress.value = null;
    await tester.pump();

    expect(find.text('Analisando sua galeria · 40 de 100'), findsNothing);
    expect(find.text('Dá para liberar'), findsOneWidget);
    expect(find.text(MediaItem.formatSize(300 * _mb)), findsOneWidget);
  });

  testWidgets('thermal pause says so in the progress line', (tester) async {
    await _pump(
      tester,
      result: _full,
      progress: (done: 3, total: 9, paused: true),
    );

    expect(find.text('Pausado para não esquentar o iPhone'), findsOneWidget);
  });

  testWidgets('unknown freeable shows a skeleton instead of 0 B', (
    tester,
  ) async {
    await _pump(tester, knowsFreeable: false);

    expect(find.byKey(const Key('freeable-skeleton')), findsOneWidget);
    expect(find.text('0 B'), findsNothing);
  });

  testWidgets('tiles show a loading state before results exist', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.byType(CategoryTile), findsNWidgets(4));
    expect(find.text('Tudo limpo'), findsNothing);
    expect(find.textContaining('0 fotos'), findsNothing);
  });

  testWidgets('tip disappears after OK and stays hidden on rebuild', (
    tester,
  ) async {
    await _pump(tester, result: _full, prefs: {});

    expect(
      find.text('Toque numa categoria para liberar espaço'),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Toque numa categoria para liberar espaço'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('homeTipSeen'), isTrue);

    final scanner = FakeScanner(result: _full);
    addTearDown(scanner.dispose);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _app(
        HomeScreen(
          device: FakeDevice(),
          scanner: scanner,
          permissionState: () async => PermissionState.authorized,
          onThisDay: () async => const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Toque numa categoria para liberar espaço'), findsNothing);
  });

  testWidgets('no overflow at 360 pt wide with textScaler 1.3', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _pump(
      tester,
      result: {..._full, CategoryId.blurry: _summary(CategoryId.blurry, 0, 0)},
      prefs: {},
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'permission denied shows the permission card and the storage card',
    (tester) async {
      await _pump(tester, denied: true);

      expect(find.byType(PermissionCard), findsOneWidget);
      expect(find.text('Abrir Ajustes'), findsOneWidget);
      expect(find.byType(StorageCard), findsOneWidget);
    },
  );

  testWidgets('first launch asks for access once and scans when granted', (
    tester,
  ) async {
    final scanner = await _pump(
      tester,
      permission: PermissionState.notDetermined,
    );

    expect(scanner.requests, 1);
    expect(scanner.starts, 1);
    expect(find.byType(PermissionCard), findsNothing);
    expect(find.byType(StorageCard), findsOneWidget);
  });

  testWidgets('first launch shows the denied card when access is refused', (
    tester,
  ) async {
    final scanner = await _pump(
      tester,
      permission: PermissionState.notDetermined,
      request: () async => false,
    );

    expect(scanner.requests, 1);
    expect(scanner.starts, 0);
    expect(find.byType(PermissionCard), findsOneWidget);
    expect(find.text('Abrir Ajustes'), findsOneWidget);
  });

  testWidgets('resume after the iOS alert neither asks again nor scans twice', (
    tester,
  ) async {
    final device = FakeDevice();
    final answer = Completer<bool>();
    var state = PermissionState.notDetermined;
    final scanner = await _pump(
      tester,
      device: device,
      permissionState: () async => state,
      request: () => answer.future,
    );
    expect(scanner.requests, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    state = PermissionState.authorized;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    answer.complete(true);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(scanner.requests, 1);
    expect(scanner.starts, 1);
    expect(device.galleryCalls, 1);
  });

  testWidgets('authorized launch starts the scan once', (tester) async {
    final scanner = await _pump(tester, result: _full);

    expect(scanner.starts, 1);
    expect(find.byType(PermissionCard), findsNothing);
  });

  testWidgets('large videos hold the scan while open, other categories keep '
      'it running, and returning rescans', (tester) async {
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final device = FakeDevice();
    final scanner = await _pump(tester, result: _full, device: device);

    await tester.ensureVisible(find.text('Vídeos grandes'));
    await tester.tap(find.text('Vídeos grandes'));
    await tester.pumpAndSettle();
    expect(find.text('Tudo limpo por aqui'), findsOneWidget);
    expect(scanner.events, ['start', 'hold']);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Duplicadas'));
    await tester.tap(find.text('Duplicadas'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    expect(scanner.events, [
      'start',
      'hold',
      'release',
      'rescan:largeVideos',
      'rescan:duplicates',
    ]);
    expect(device.galleryCalls, 1);
  });

  testWidgets('returning from swipe rescans nothing', (tester) async {
    const channel = MethodChannel('com.fluttercandies/photo_manager');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'requestPermissionExtend' ? 2 : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final device = FakeDevice();
    final scanner = await _pump(tester, result: _full, device: device);

    await tester.scrollUntilVisible(find.byType(ReviewCard), 200);
    await tester.tap(find.byType(ReviewCard));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    expect(scanner.events, ['start']);
    expect(device.galleryCalls, 1);
  });

  testWidgets('review card is hidden until access is granted', (tester) async {
    await _pump(
      tester,
      permission: PermissionState.notDetermined,
      request: () async => false,
    );

    expect(find.byType(ReviewCard), findsNothing);
  });

  testWidgets('granting on first launch loads gallery and on this day once', (
    tester,
  ) async {
    final device = FakeDevice();
    var onThisDayCalls = 0;
    final scanner = await _pump(
      tester,
      permission: PermissionState.notDetermined,
      device: device,
      onThisDay: () async {
        onThisDayCalls++;
        return const [];
      },
    );

    expect(scanner.starts, 1);
    expect(device.galleryCalls, 1);
    expect(onThisDayCalls, 1);
  });

  testWidgets('no category tiles while the request is pending', (tester) async {
    final answer = Completer<bool>();
    await _pump(
      tester,
      result: _full,
      permission: PermissionState.notDetermined,
      request: () => answer.future,
    );

    expect(find.byType(CategoryTile), findsNothing);
    expect(find.text('Limpar'), findsNothing);
    expect(find.byType(PermissionCard), findsNothing);
    answer.complete(false);
    await tester.pumpAndSettle();
    expect(find.byType(CategoryTile), findsNothing);
  });

  testWidgets('no category tiles while access is denied', (tester) async {
    await _pump(tester, denied: true);

    expect(find.byType(CategoryTile), findsNothing);
    expect(find.text('Limpar'), findsNothing);
    expect(find.text('Outras'), findsNothing);
  });

  testWidgets('storage failure shows a neutral storage card', (tester) async {
    await _pump(tester, result: _full, device: FakeDevice(fails: true));

    expect(tester.takeException(), isNull);
    expect(find.byType(StorageCard), findsOneWidget);
    expect(find.text('Armazenamento indisponível'), findsOneWidget);
    expect(find.byType(CategoryTile), findsNWidgets(4));
  });

  testWidgets('tiny photo share on a nearly full disk does not overflow the '
      'storage bar', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: StorageCard(
            storage: DeviceStorage(totalBytes: 494 * _gb, freeBytes: 0),
            photoBytes: 12 * _mb,
            videoBytes: 12 * _mb,
            freeableBytes: 0,
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('iPhone and iCloud split fits 360 pt with textScaler 1.3', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: Scaffold(
            body: StorageCard(
              storage: DeviceStorage(totalBytes: 256 * _gb, freeBytes: 8 * _gb),
              photoBytes: 90 * _gb,
              videoBytes: 50 * _gb,
              freeableBytes: 999 * _mb,
              freeableCloudBytes: 128 * _gb,
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  group('on this day', () {
    const photos = MethodChannel('com.fluttercandies/photo_manager');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final deleteCalls = <Object?>[];

    AssetEntity photo(String id, int year, int hour) => AssetEntity(
      id: id,
      typeInt: 1,
      width: 100,
      height: 100,
      createDateSecond:
          DateTime(year, 12, 29, hour).millisecondsSinceEpoch ~/ 1000,
    );

    final assets = [
      photo('a', 2025, 10),
      photo('b', 2025, 9),
      photo('c', 2024, 8),
    ];

    Future<FakeScanner> pumpTall(
      WidgetTester tester, [
      List<AssetEntity> found = const [],
    ]) {
      tester.view.physicalSize = const Size(400, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return _pump(tester, onThisDay: () async => found);
    }

    setUp(() {
      KeptMediaService.resetInstance();
      deleteCalls.clear();
      messenger.setMockMethodCallHandler(
        const MethodChannel('pickfew/device'),
        (call) async => null,
      );
      messenger.setMockMethodCallHandler(photos, (call) async {
        if (call.method != 'deleteWithIds') return null;
        deleteCalls.add(call.arguments);
        return ['b'];
      });
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(photos, null);
      messenger.setMockMethodCallHandler(
        const MethodChannel('pickfew/device'),
        null,
      );
      KeptMediaService.resetInstance();
    });

    test('groups by year, newest year first, oldest photo first', () {
      final years = groupByYear(assets);
      expect([
        for (final year in years) [for (final a in year) a.id],
      ], [
        ['b', 'a'],
        ['c'],
      ]);
    });

    Finder card(String year) => find.ancestor(
      of: find.text(year),
      matching: find.byType(GestureDetector),
    );

    testWidgets('one card per year with its count', (tester) async {
      await pumpTall(tester, assets);

      expect(find.text('Neste dia'), findsOneWidget);
      expect(find.text('2025'), findsOneWidget);
      expect(find.text('2 itens'), findsOneWidget);
      expect(find.text('2024'), findsOneWidget);
      expect(find.text('1 item'), findsOneWidget);
    });

    testWidgets('empty on this day hides the section', (tester) async {
      await pumpTall(tester);

      expect(find.text('Neste dia'), findsNothing);
      expect(find.byType(OnThisDayStrip), findsNothing);
    });

    testWidgets('tapping a year opens its photos in time order', (
      tester,
    ) async {
      final scanner = await pumpTall(tester, assets);

      await tester.tap(card('2025'));
      await tester.pumpAndSettle();

      expect(find.byType(OnThisDayViewer), findsOneWidget);
      expect(find.text('29 de dezembro de 2025'), findsOneWidget);
      expect(find.text('1 de 2'), findsOneWidget);
      expect(scanner.events, contains('hold'));
    });

    testWidgets('Manter and Apagar advance and update the strip', (
      tester,
    ) async {
      final scanner = await pumpTall(tester, assets);
      await tester.tap(card('2025'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apagar'));
      await tester.pumpAndSettle();
      expect(find.byType(DeleteConfirmDialog), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(DeleteConfirmDialog),
          matching: find.text('Apagar'),
        ),
      );
      await tester.pumpAndSettle();

      expect(deleteCalls, hasLength(1));
      expect(scanner.forgotten, [
        {'b'},
      ]);
      expect(find.text('1 de 1'), findsOneWidget);

      await tester.tap(find.text('Manter'));
      await tester.pumpAndSettle();

      expect(KeptMediaService().isKept('a'), isTrue);
      expect(find.byType(OnThisDayViewer), findsNothing);
      expect(scanner.events, containsAllInOrder(['hold', 'release']));
      expect(find.text('2025'), findsNothing);
      expect(find.text('2024'), findsOneWidget);
      expect(find.text('1 item'), findsOneWidget);
    });

    testWidgets('handling the last year hides the section', (tester) async {
      await pumpTall(tester, [photo('c', 2024, 8)]);
      await tester.tap(card('2024'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Manter'));
      await tester.pumpAndSettle();

      expect(find.byType(OnThisDayViewer), findsNothing);
      expect(find.text('Neste dia'), findsNothing);
    });
  });
}
