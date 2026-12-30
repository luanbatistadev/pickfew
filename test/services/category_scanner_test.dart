import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pickfew/services/asset_store.dart';
import 'package:pickfew/services/category_scanner.dart';
import 'package:pickfew/services/category_summary.dart';
import 'package:pickfew/services/device_info_channel.dart';
import 'package:pickfew/services/kept_media_service.dart';
import 'package:pickfew/services/screenshot_detector_service.dart';

const mb = 1024 * 1024;

AssetRecord image(
  String id, {
  int modified = 1,
  int created = 0,
  bool screenshot = false,
  bool favorite = false,
  int width = 10,
}) => AssetRecord(
  id: id,
  modified: modified,
  created: created,
  isScreenshot: screenshot,
  favorite: favorite,
  width: width,
  height: width,
);

AssetRecord video(String id, {int modified = 1, bool favorite = false}) =>
    AssetRecord(
      id: id,
      modified: modified,
      kind: kindVideo,
      favorite: favorite,
      width: 10,
      height: 10,
    );

class FakeDevice extends DeviceInfoChannel {
  List<AssetRecord> library;
  final Map<String, int> sizes;
  final Map<String, int> cloud;
  LibraryChange? change;
  Completer<void>? changeGate;
  final thermal = StreamController<ThermalLevel>.broadcast();
  final libraryEvents = StreamController<void>.broadcast();
  final List<List<String>> sizeCalls = [];
  final List<List<String>?> stampCalls = [];
  final List<Uint8List?> tokensSent = [];

  FakeDevice(
    this.library, {
    this.sizes = const {},
    this.cloud = const {},
    this.change,
  });

  @override
  Future<LibraryChange?> changesSince(Uint8List? token) async {
    tokensSent.add(token);
    await changeGate?.future;
    return change ??
        (
          full: true,
          token: Uint8List.fromList([1]),
          changed: <String>[],
          deleted: <String>[],
        );
  }

  @override
  Future<List<AssetRecord>?> assetStamps([List<String>? ids]) async {
    stampCalls.add(ids);
    if (ids == null) return library;
    return [
      for (final r in library)
        if (ids.contains(r.id)) r,
    ];
  }

  @override
  Future<({Map<String, int> local, Map<String, int> cloud})> fileSizes(
    List<String> assetIds,
  ) async {
    sizeCalls.add(assetIds);
    return (
      local: {
        for (final id in assetIds)
          if (sizes.containsKey(id)) id: sizes[id]!,
      },
      cloud: {
        for (final id in assetIds)
          if (cloud.containsKey(id)) id: cloud[id]!,
      },
    );
  }

  @override
  Stream<ThermalLevel> thermalChanges() => thermal.stream;

  @override
  Stream<void> libraryChanges() => libraryEvents.stream;
}

class FakeAnalyzer {
  final Map<String, int> hashes;
  final Map<String, double> blur;
  final Set<String> unreadable;
  final Duration delay;
  final List<String> analyzed = [];

  FakeAnalyzer({
    this.hashes = const {},
    this.blur = const {},
    this.unreadable = const {},
    this.delay = Duration.zero,
  });

  Future<Map<String, ImageAnalysis>> call(List<AssetRecord> images) async {
    if (delay > Duration.zero) await Future.delayed(delay);
    analyzed.addAll(images.map((r) => r.id));
    return {
      for (final r in images)
        r.id: (
          hash: r.hash == null ? hashes[r.id] ?? uniqueHash(r.id) : null,
          blur: unreadable.contains(r.id) ? null : blur[r.id] ?? 500,
        ),
    };
  }
}

int uniqueHash(String id) => id.hashCode * 0x9E3779B97F4A7C15;

class FakeVerifier {
  final List<List<String>> calls = [];

  Future<List<List<String>>> call(List<List<String>> candidates) async {
    calls.addAll(candidates);
    return candidates;
  }
}

const sharedHash = 0x0F0F0F0F0F0F0F0F;
const otherHash = 0x00FF00FF00FF00FF;

class GatedStore extends AssetStore {
  Completer<void>? completeGate;
  final completeWriteStarted = Completer<void>();

  @override
  Future<void> write(
    List<AssetRecord> rows, {
    List<String> deletes = const [],
    Set<String> dropVerified = const {},
    Uint8List? newToken,
    bool markComplete = false,
  }) async {
    if (markComplete && completeGate != null) {
      if (!completeWriteStarted.isCompleted) completeWriteStarted.complete();
      await completeGate!.future;
    }
    return super.write(
      rows,
      deletes: deletes,
      dropVerified: dropVerified,
      newToken: newToken,
      markComplete: markComplete,
    );
  }
}

Future<AssetStore> openStore([Database? database, AssetStore? into]) async {
  final store = into ?? AssetStore();
  await store.openWith(
    database ??
        await databaseFactory.openDatabase(
          inMemoryDatabasePath,
          options: OpenDatabaseOptions(singleInstance: false),
        ),
  );
  return store;
}

CategoryScanner scannerWith({
  required FakeDevice device,
  required AssetStore store,
  FakeAnalyzer? analyzer,
  FakeVerifier? verifier,
  bool permission = true,
}) => CategoryScanner(
  device: device,
  store: store,
  requestPermission: () async => permission,
  analyze: (analyzer ?? FakeAnalyzer()).call,
  verify: (verifier ?? FakeVerifier()).call,
  fallbackStamps: () async => throw StateError('no fallback in tests'),
);

Future<void> until(bool Function() condition) async {
  for (var i = 0; i < 1000 && !condition(); i++) {
    await Future.delayed(const Duration(milliseconds: 5));
  }
  expect(condition(), isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(KeptMediaService.resetInstance);

  test('first scan analyzes the library, fills every category and saves the '
      'token', () async {
    final store = await openStore();
    final device = FakeDevice(
      [
        image('shot', screenshot: true, created: 5),
        image('blurry'),
        image('dupKeeper', width: 20),
        image('dupCopy'),
        video('big'),
        video('small'),
      ],
      sizes: {
        'shot': 3,
        'blurry': 4,
        'dupKeeper': 50,
        'dupCopy': 40,
        'big': 150 * mb,
        'small': 99 * mb,
      },
      cloud: {'big': 10},
    );
    final analyzer = FakeAnalyzer(
      hashes: {
        'dupKeeper': sharedHash,
        'dupCopy': sharedHash,
        'shot': otherHash,
      },
      blur: {'blurry': 20, 'shot': 500, 'dupKeeper': 500, 'dupCopy': 500},
    );
    final scanner = scannerWith(
      device: device,
      store: store,
      analyzer: analyzer,
    );

    await scanner.start();

    final s = scanner.summaries.value;
    expect(s[CategoryId.screenshots]!.count, 1);
    expect(s[CategoryId.screenshots]!.bytes, 3);
    expect(s[CategoryId.blurry]!.count, 1);
    expect(s[CategoryId.blurry]!.coverAssetId, 'blurry');
    expect(s[CategoryId.duplicates]!.count, 1);
    expect(s[CategoryId.duplicates]!.bytes, 40);
    expect(s[CategoryId.duplicates]!.coverAssetId, 'dupCopy');
    expect(s[CategoryId.largeVideos]!.count, 1);
    expect(s[CategoryId.largeVideos]!.cloudBytes, 10);
    expect(scanner.freeableKnown.value, isTrue);
    expect(scanner.freeableBytes.value, 3 + 4 + 40 + 150 * mb);
    expect(store.token, [1]);
    expect(store.complete, isTrue);
    expect(store.records.values.every((r) => r.analyzed), isTrue);
    expect(
      analyzer.analyzed,
      unorderedEquals(['shot', 'blurry', 'dupKeeper', 'dupCopy']),
    );
    expect(scanner.scanProgress.value, isNull);
    expect(scanner.isScanning.value, isFalse);
    scanner.dispose();
  });

  test(
    'cached results show before any queue work and without PhotoKit',
    () async {
      final store = await openStore();
      await store.write(
        [
          image(
            'shot',
            screenshot: true,
          ).withAnalysis(bytes: 3, analyzed: true),
          image(
            'a',
            width: 20,
          ).withAnalysis(hash: sharedHash, blur: 500, bytes: 5, analyzed: true),
          image(
            'b',
          ).withAnalysis(hash: sharedHash, blur: 500, bytes: 6, analyzed: true),
          image(
            'fuzzy',
          ).withAnalysis(hash: otherHash, blur: 10, bytes: 7, analyzed: true),
          video('big').withAnalysis(bytes: 200 * mb, cloud: 0, analyzed: true),
        ],
        newToken: Uint8List.fromList([4]),
        markComplete: true,
      );
      store.verified[candidateKey(['a', 'b'])] = [
        ['a', 'b'],
      ];
      final device = FakeDevice(const [])
        ..change = (
          full: false,
          token: Uint8List.fromList([4]),
          changed: [],
          deleted: [],
        )
        ..changeGate = Completer<void>();
      final analyzer = FakeAnalyzer();
      final verifier = FakeVerifier();
      final scanner = scannerWith(
        device: device,
        store: store,
        analyzer: analyzer,
        verifier: verifier,
      );

      final run = scanner.start();
      await until(() => device.tokensSent.isNotEmpty);

      final s = scanner.summaries.value;
      expect(s[CategoryId.screenshots]!.count, 1);
      expect(s[CategoryId.duplicates]!.count, 1);
      expect(s[CategoryId.duplicates]!.bytes, 6);
      expect(s[CategoryId.blurry]!.count, 1);
      expect(s[CategoryId.largeVideos]!.bytes, 200 * mb);
      expect(scanner.freeableKnown.value, isTrue);
      expect(scanner.freeableBytes.value, 3 + 6 + 7 + 200 * mb);
      expect(device.tokensSent.single, [4]);

      device.changeGate!.complete();
      await run;
      expect(analyzer.analyzed, isEmpty);
      expect(device.sizeCalls, isEmpty);
      expect(device.stampCalls, isEmpty);
      expect(verifier.calls, isEmpty);
      scanner.dispose();
    },
  );

  test('an incremental change analyzes only new ids, removes deleted ones and '
      're-verifies only groups touching them', () async {
    final store = await openStore();
    await store.write(
      [
        image(
          'a',
          width: 20,
        ).withAnalysis(hash: sharedHash, blur: 500, bytes: 5, analyzed: true),
        image(
          'b',
        ).withAnalysis(hash: sharedHash, blur: 500, bytes: 6, analyzed: true),
        image(
          'x',
          width: 20,
        ).withAnalysis(hash: otherHash, blur: 500, bytes: 1, analyzed: true),
        image(
          'y',
        ).withAnalysis(hash: otherHash, blur: 500, bytes: 2, analyzed: true),
        image('old').withAnalysis(blur: 10, bytes: 9, analyzed: true),
      ],
      newToken: Uint8List.fromList([1]),
      markComplete: true,
    );
    store.verified[candidateKey(['a', 'b'])] = [
      ['a', 'b'],
    ];
    store.verified[candidateKey(['x', 'y'])] = [
      ['x', 'y'],
    ];
    final device = FakeDevice(
      [image('new')],
      sizes: {'new': 8},
      change: (
        full: false,
        token: Uint8List.fromList([2]),
        changed: ['new'],
        deleted: ['old'],
      ),
    );
    final analyzer = FakeAnalyzer(
      hashes: {'new': sharedHash},
      blur: {'new': 500},
    );
    final verifier = FakeVerifier();
    final scanner = scannerWith(
      device: device,
      store: store,
      analyzer: analyzer,
      verifier: verifier,
    );

    await scanner.start();

    expect(device.stampCalls, [
      ['new'],
    ]);
    expect(device.sizeCalls, [
      ['new'],
    ]);
    expect(analyzer.analyzed, ['new']);
    expect(store.records.containsKey('old'), isFalse);
    expect(verifier.calls.single, unorderedEquals(['a', 'b', 'new']));
    expect(scanner.summaries.value[CategoryId.blurry]!.count, 0);
    expect(scanner.summaries.value[CategoryId.duplicates]!.count, 3);
    expect(store.token, [2]);
    scanner.dispose();
  });

  test('an expired token falls back to a full diff', () async {
    final store = await openStore();
    await store.write(
      [
        image('stay').withAnalysis(bytes: 1, blur: 500, analyzed: true),
        image('gone').withAnalysis(bytes: 1, blur: 500, analyzed: true),
      ],
      newToken: Uint8List.fromList([1]),
      markComplete: true,
    );
    final device = FakeDevice(
      [image('stay'), image('added')],
      change: (
        full: true,
        token: Uint8List.fromList([7]),
        changed: [],
        deleted: [],
      ),
    );
    final analyzer = FakeAnalyzer();
    final scanner = scannerWith(
      device: device,
      store: store,
      analyzer: analyzer,
    );

    await scanner.start();

    expect(device.stampCalls, [null]);
    expect(store.records.keys, unorderedEquals(['stay', 'added']));
    expect(analyzer.analyzed, ['added']);
    expect(store.token, [7]);
    scanner.dispose();
  });

  test('an interrupted first scan resumes where it stopped', () async {
    final database = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    final library = [for (var i = 0; i < 60; i++) image('p$i')];
    final first = scannerWith(
      device: FakeDevice(library),
      store: await openStore(database),
      analyzer: FakeAnalyzer(delay: const Duration(milliseconds: 20)),
    );

    final run = first.start();
    await until(() => (first.scanProgress.value?.done ?? 0) > 0);
    first.dispose();
    await run;

    final resumedStore = await openStore(database);
    final done = resumedStore.records.values.where((r) => r.analyzed).length;
    expect(done, greaterThan(0));
    expect(done, lessThan(60));
    expect(resumedStore.token, [1]);

    final device = FakeDevice(library)
      ..change = (
        full: false,
        token: Uint8List.fromList([1]),
        changed: [],
        deleted: [],
      );
    final analyzer = FakeAnalyzer();
    final second = scannerWith(
      device: device,
      store: resumedStore,
      analyzer: analyzer,
    );
    await second.start();

    expect(analyzer.analyzed, hasLength(60 - done));
    expect(device.sizeCalls, isEmpty);
    expect(resumedStore.records.values.every((r) => r.analyzed), isTrue);
    second.dispose();
  });

  test('progress counts each queued asset once and clears when it is empty', () async {
    final store = await openStore();
    final scanner = scannerWith(
      device: FakeDevice([image('a'), image('b'), video('v')]),
      store: store,
    );
    final seen = <ScanProgress?>[];
    scanner.scanProgress.addListener(
      () => seen.add(scanner.scanProgress.value),
    );

    await scanner.start();

    expect(seen.first, (done: 0, total: 0, paused: false));
    expect(seen, contains((done: 0, total: 3, paused: false)));
    expect(seen, contains((done: 1, total: 3, paused: false)));
    expect(seen, contains((done: 3, total: 3, paused: false)));
    expect(
      seen.whereType<ScanProgress>().every((p) => p.total == 3 || p.total == 0),
      isTrue,
    );
    expect(seen.last, isNull);
    scanner.dispose();
  });

  test(
    'a first scan does not show a category as clean before it is checked',
    () async {
      final store = await openStore();
      final scanner = scannerWith(
        device: FakeDevice([image('a'), image('b')]),
        store: store,
        analyzer: FakeAnalyzer(delay: const Duration(milliseconds: 50)),
      );
      final run = scanner.start();

      await until(
        () => scanner.summaries.value.containsKey(CategoryId.screenshots),
      );
      expect(scanner.summaries.value.containsKey(CategoryId.blurry), isFalse);
      expect(
        scanner.summaries.value.containsKey(CategoryId.duplicates),
        isFalse,
      );
      expect(scanner.freeableKnown.value, isFalse);

      await run;
      expect(scanner.summaries.value.keys, unorderedEquals(CategoryId.values));
      scanner.dispose();
    },
  );

  test('app lifecycle pauses between chunks and resume continues', () async {
    final analyzer = FakeAnalyzer(delay: const Duration(milliseconds: 10));
    final scanner = scannerWith(
      device: FakeDevice([for (var i = 0; i < 100; i++) image('p$i')]),
      store: await openStore(),
      analyzer: analyzer,
    );

    final run = scanner.start();
    await until(() => analyzer.analyzed.isNotEmpty);
    scanner.didChangeAppLifecycleState(AppLifecycleState.inactive);
    scanner.didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future.delayed(const Duration(milliseconds: 60));
    final whilePaused = analyzer.analyzed.length;
    await Future.delayed(const Duration(milliseconds: 100));
    expect(analyzer.analyzed.length, whilePaused);
    expect(whilePaused, lessThan(100));
    expect(scanner.isScanning.value, isTrue);

    scanner.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await run;
    expect(analyzer.analyzed, hasLength(100));
    scanner.dispose();
  });

  test('hold stops the queue, lifecycle resume keeps it held and release '
      'continues', () async {
    final analyzer = FakeAnalyzer(delay: const Duration(milliseconds: 10));
    final scanner = scannerWith(
      device: FakeDevice([for (var i = 0; i < 100; i++) image('p$i')]),
      store: await openStore(),
      analyzer: analyzer,
    );

    final run = scanner.start();
    await until(() => analyzer.analyzed.isNotEmpty);
    scanner.hold();
    scanner.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future.delayed(const Duration(milliseconds: 60));
    final whileHeld = analyzer.analyzed.length;
    await Future.delayed(const Duration(milliseconds: 100));
    expect(analyzer.analyzed.length, whileHeld);

    scanner.release();
    await run;
    expect(analyzer.analyzed, hasLength(100));
    scanner.dispose();
  });

  test('serious thermal stops with a paused progress and nominal restarts '
      'once', () async {
    final store = await openStore();
    final device = FakeDevice([for (var i = 0; i < 100; i++) image('p$i')]);
    final analyzer = FakeAnalyzer(delay: const Duration(milliseconds: 10));
    final scanner = scannerWith(
      device: device,
      store: store,
      analyzer: analyzer,
    );

    final run = scanner.start();
    await until(() => analyzer.analyzed.isNotEmpty);
    device.thermal.add(ThermalLevel.serious);
    await run;

    expect(scanner.isScanning.value, isFalse);
    expect(scanner.scanProgress.value!.paused, isTrue);
    expect(analyzer.analyzed.length, lessThan(100));

    device.thermal.add(ThermalLevel.nominal);
    device.thermal.add(ThermalLevel.fair);
    await until(() => !scanner.isScanning.value && store.complete);
    expect(analyzer.analyzed.toSet(), hasLength(100));
    expect(scanner.scanProgress.value, isNull);
    scanner.dispose();
  });

  test('favorites and kept items are left out at read time', () async {
    final store = await openStore();
    await store.write([
      image(
        'fav',
        screenshot: true,
        favorite: true,
      ).withAnalysis(bytes: 1, blur: 1, analyzed: true),
      image(
        'kept',
        screenshot: true,
      ).withAnalysis(bytes: 1, blur: 1, analyzed: true),
      image(
        'shot',
        screenshot: true,
      ).withAnalysis(bytes: 1, blur: 500, analyzed: true),
      video(
        'favVideo',
        favorite: true,
      ).withAnalysis(bytes: 500 * mb, analyzed: true),
      image(
        'favDup',
        favorite: true,
      ).withAnalysis(hash: sharedHash, blur: 500, bytes: 1, analyzed: true),
      image(
        'dup',
        width: 90,
      ).withAnalysis(hash: sharedHash, blur: 500, bytes: 2, analyzed: true),
    ], markComplete: true);
    store.verified[candidateKey(['favDup', 'dup'])] = [
      ['favDup', 'dup'],
    ];
    KeptMediaService().trackKept('kept');
    final scanner = scannerWith(
      device: FakeDevice(const [])
        ..change = (full: false, token: null, changed: [], deleted: []),
      store: store,
    );

    await scanner.start();

    final s = scanner.summaries.value;
    expect(s[CategoryId.screenshots]!.count, 1);
    expect(s[CategoryId.screenshots]!.coverAssetId, 'shot');
    expect(s[CategoryId.blurry]!.count, 0);
    expect(s[CategoryId.largeVideos]!.count, 0);
    expect(s[CategoryId.duplicates]!.count, 1);
    expect(s[CategoryId.duplicates]!.coverAssetId, 'dup');
    scanner.dispose();
  });

  test('large videos lists only 100 MB or more, biggest first, and deleted '
      'ones leave the result', () async {
    final store = await openStore();
    await store.write([
      video('edge').withAnalysis(bytes: 100 * mb, analyzed: true),
      video(
        'big',
      ).withAnalysis(bytes: 100 * mb, cloud: 200 * mb, analyzed: true),
      video('small').withAnalysis(bytes: 99 * mb, analyzed: true),
    ], markComplete: true);
    final scanner = scannerWith(
      device: FakeDevice(const [])
        ..change = (full: false, token: null, changed: [], deleted: []),
      store: store,
    );
    await scanner.start();

    final list = await scanner.largeVideos().last;
    expect(list.map((v) => v.item.asset.id), ['big', 'edge']);
    expect(list.first.cloudBytes, 200 * mb);
    expect(list.first.item.isVideo, isTrue);
    expect(
      scanner.summaries.value[CategoryId.largeVideos]!.coverAssetId,
      'big',
    );

    scanner.forget({'big'});
    expect(scanner.summaries.value[CategoryId.largeVideos]!.count, 1);
    expect((await scanner.largeVideos().last).single.item.asset.id, 'edge');
    scanner.dispose();
  });

  test('denied permission flags it and scans nothing', () async {
    final device = FakeDevice([image('a')]);
    final scanner = scannerWith(
      device: device,
      store: await openStore(),
      permission: false,
    );

    await scanner.start();

    expect(scanner.permissionDenied.value, isTrue);
    expect(device.tokensSent, isEmpty);
    expect(device.sizeCalls, isEmpty);
    scanner.dispose();
  });

  test('a library change runs the change path after a debounce', () async {
    final store = await openStore();
    final device = FakeDevice([image('a')]);
    final scanner = scannerWith(device: device, store: store);
    await scanner.start();
    expect(device.tokensSent, hasLength(1));

    device.library = [image('a'), image('b')];
    device.change = (
      full: false,
      token: Uint8List.fromList([5]),
      changed: ['b'],
      deleted: [],
    );
    device.libraryEvents.add(null);
    device.libraryEvents.add(null);
    await Future.delayed(const Duration(milliseconds: 500));
    expect(device.tokensSent, hasLength(1));

    await until(() => store.token?.first == 5 && !scanner.isScanning.value);
    expect(device.tokensSent, hasLength(2));
    expect(device.tokensSent.last, [1]);
    expect(store.records.keys, unorderedEquals(['a', 'b']));
    scanner.dispose();
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('rescan while running queues one more pass', () async {
    final device = FakeDevice([image('a')])..changeGate = Completer<void>();
    final scanner = scannerWith(device: device, store: await openStore());

    final run = scanner.start();
    await until(() => device.tokensSent.isNotEmpty);
    final again = scanner.rescan(CategoryId.blurry);
    device.changeGate!.complete();
    await Future.wait([run, again]);

    expect(device.tokensSent, hasLength(2));
    scanner.dispose();
  });

  test('a rescan that lands after the last pass check still runs again', () async {
    final store = GatedStore()..completeGate = Completer<void>();
    await openStore(null, store);
    final device = FakeDevice([image('a')]);
    final scanner = scannerWith(device: device, store: store);

    final run = scanner.start();
    await store.completeWriteStarted.future;
    final again = scanner.rescan(CategoryId.blurry);
    store.completeGate!.complete();
    await Future.wait([run, again]);

    expect(device.tokensSent, hasLength(2));
    scanner.dispose();
  });

  test('a failed thumbnail is retried on later launches up to three times, '
      'then only when modified', () async {
    final database = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    final analyzer = FakeAnalyzer(
      hashes: {'ok': otherHash, 'cloud': sharedHash},
      unreadable: {'cloud'},
    );
    Future<AssetStore> launch(FakeDevice device) async {
      final store = await openStore(database);
      final scanner = scannerWith(
        device: device,
        store: store,
        analyzer: analyzer,
      );
      await scanner.start();
      scanner.dispose();
      return store;
    }

    var store = await launch(FakeDevice([image('ok'), image('cloud')]));
    expect(store.records['cloud']!.attempts, 1);
    expect(store.records['cloud']!.analyzed, isFalse);
    expect(store.records['cloud']!.hash, sharedHash);
    expect(store.records['ok']!.analyzed, isTrue);
    expect(store.complete, isTrue);

    FakeDevice unchanged() => FakeDevice(const [])
      ..change = (
        full: false,
        token: null,
        changed: <String>[],
        deleted: <String>[],
      );
    analyzer.analyzed.clear();
    store = await launch(unchanged());
    expect(analyzer.analyzed, ['cloud']);
    expect(store.records['cloud']!.attempts, 2);

    store = await launch(unchanged());
    expect(store.records['cloud']!.attempts, 3);
    expect(store.records['cloud']!.analyzed, isTrue);

    analyzer.analyzed.clear();
    await launch(unchanged());
    expect(analyzer.analyzed, isEmpty);

    store = await launch(
      FakeDevice([image('cloud', modified: 2)])
        ..change = (
          full: false,
          token: null,
          changed: ['cloud'],
          deleted: <String>[],
        ),
    );
    expect(analyzer.analyzed, ['cloud']);
    expect(store.records['cloud']!.attempts, 1);
    expect(store.records['cloud']!.analyzed, isFalse);
    await database.close();
  });

  test('a failed thumbnail is not retried again in the same session', () async {
    final store = await openStore();
    final device = FakeDevice([image('cloud')]);
    final analyzer = FakeAnalyzer(unreadable: {'cloud'});
    final scanner = scannerWith(
      device: device,
      store: store,
      analyzer: analyzer,
    );
    await scanner.start();
    device.change = (
      full: false,
      token: null,
      changed: <String>[],
      deleted: <String>[],
    );
    await scanner.rescan(CategoryId.blurry);

    expect(analyzer.analyzed, ['cloud']);
    expect(device.tokensSent, hasLength(2));
    expect(scanner.summaries.value.keys, unorderedEquals(CategoryId.values));
    scanner.dispose();
  });

  test('screens read groups, blurry photos and screenshots from the store, '
      'and forgotten ids disappear', () async {
    final store = await openStore();
    final now = DateTime.now();
    int daysAgo(int days) =>
        now.subtract(Duration(days: days)).millisecondsSinceEpoch;
    await store.write([
      image(
        'a',
      ).withAnalysis(hash: sharedHash, blur: 500, bytes: 5, analyzed: true),
      image(
        'b',
        width: 40,
      ).withAnalysis(hash: sharedHash, blur: 500, bytes: 6, analyzed: true),
      image(
        'c',
      ).withAnalysis(hash: sharedHash, blur: 500, bytes: 7, analyzed: true),
      image('soft').withAnalysis(blur: 60, bytes: 1, analyzed: true),
      image('mush').withAnalysis(blur: 5, bytes: 1, analyzed: true),
      image(
        'new',
        screenshot: true,
        created: daysAgo(1),
      ).withAnalysis(blur: 500, bytes: 3, cloud: 4, analyzed: true),
      image(
        'old',
        screenshot: true,
        created: daysAgo(400),
      ).withAnalysis(blur: 500, bytes: 1, analyzed: true),
    ], markComplete: true);
    store.verified[candidateKey(['a', 'b', 'c'])] = [
      ['a', 'b', 'c'],
    ];
    KeptMediaService().trackKept('c');
    final scanner = scannerWith(
      device: FakeDevice(const [])
        ..change = (
          full: false,
          token: null,
          changed: <String>[],
          deleted: <String>[],
        ),
      store: store,
    );
    await scanner.start();

    final groups = scanner.duplicateGroups();
    expect(groups.single.items.map((i) => i.asset.id), ['b', 'a']);
    expect(groups.single.suggestedDeletions, ['a']);
    expect(scanner.blurryPhotos().map((p) => p.item.asset.id), [
      'mush',
      'soft',
    ]);
    final shots = scanner.screenshotGroups();
    expect(shots[ScreenshotAge.lastWeek]!.items.single.asset.id, 'new');
    expect(shots[ScreenshotAge.olderThan6Months]!.items.single.asset.id, 'old');
    expect(scanner.sizeOf('new'), 7);

    var updates = 0;
    scanner.summaries.addListener(() => updates++);
    scanner.forget({'a', 'mush', 'new'});
    expect(updates, 1);
    expect(scanner.duplicateGroups(), isEmpty);
    expect(scanner.blurryPhotos().single.item.asset.id, 'soft');
    expect(scanner.screenshotGroups().keys, [ScreenshotAge.olderThan6Months]);
    scanner.dispose();
  });
}
