import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:swipe/models/media_item.dart';
import 'package:swipe/services/blur_detection_service.dart';
import 'package:swipe/services/category_scanner.dart';
import 'package:swipe/services/category_summary.dart';
import 'package:swipe/services/category_summary_cache.dart';
import 'package:swipe/services/device_info_channel.dart';
import 'package:swipe/services/duplicate_detector_service.dart';
import 'package:swipe/services/kept_media_service.dart';
import 'package:swipe/services/screenshot_detector_service.dart';

const mb = 1024 * 1024;

AssetEntity photo(String id, {bool favorite = false}) => AssetEntity(
  id: id,
  typeInt: 1,
  width: 10,
  height: 10,
  isFavorite: favorite,
);

AssetEntity video(String id, {bool favorite = false}) => AssetEntity(
  id: id,
  typeInt: 2,
  width: 10,
  height: 10,
  isFavorite: favorite,
);

MediaItem item(AssetEntity asset) => MediaItem.fromAsset(asset);

class FakeDevice extends DeviceInfoChannel {
  final Map<String, int> sizes;
  final Map<String, int> cloud;
  final thermal = StreamController<ThermalLevel>.broadcast();
  final List<List<String>> sizeCalls = [];

  FakeDevice([this.sizes = const {}, this.cloud = const {}]);

  @override
  Future<({Map<String, int> local, Map<String, int> cloud})> fileSizes(
    List<String> assetIds,
  ) async => (
    local: await localFileSizes(assetIds),
    cloud: {
      for (final id in assetIds)
        if (cloud.containsKey(id)) id: cloud[id]!,
    },
  );

  @override
  Future<Map<String, int>> localFileSizes(List<String> assetIds) async {
    sizeCalls.add(assetIds);
    return {
      for (final id in assetIds)
        if (sizes.containsKey(id)) id: sizes[id]!,
    };
  }

  @override
  Stream<ThermalLevel> thermalChanges() => thermal.stream;
}

class Calls {
  final List<String> names = [];
}

Stream<ScreenshotScanProgress> screenshotStream(
  List<AssetEntity> assets,
  Calls calls,
) async* {
  calls.names.add('screenshots');
  yield ScreenshotScanProgress(
    current: assets.length,
    total: assets.length,
    groups: {
      ScreenshotAge.lastWeek: ScreenshotGroup(
        age: ScreenshotAge.lastWeek,
        items: assets.map(item).toList(),
      ),
    },
    isComplete: true,
  );
}

Stream<DuplicateScanProgress> duplicateStream(
  List<DuplicateGroup> groups,
  Calls calls,
) async* {
  calls.names.add('duplicates');
  for (final group in groups) {
    yield DuplicateScanProgress(current: 0, total: 0, newGroup: group);
  }
  yield const DuplicateScanProgress(current: 0, total: 0, isComplete: true);
}

Stream<BlurryScanProgress> blurryStream(
  List<AssetEntity> assets,
  Calls calls,
) async* {
  calls.names.add('blurry');
  yield BlurryScanProgress(
    current: assets.length,
    total: assets.length,
    blurryPhotos: [
      for (final asset in assets) BlurryPhoto(item: item(asset), blurScore: 1),
    ],
    isComplete: true,
  );
}

Stream<List<AssetEntity>> videoStream(
  List<AssetEntity> assets,
  Calls calls,
) async* {
  calls.names.add('videos');
  yield assets;
}

CategoryScanner scannerWith({
  required FakeDevice device,
  required CategorySummaryCache cache,
  Calls? calls,
  List<AssetEntity> screenshots = const [],
  List<DuplicateGroup> duplicates = const [],
  List<AssetEntity> blurry = const [],
  Stream<List<AssetEntity>> Function()? videos,
  Stream<ScreenshotScanProgress> Function()? screenshotSource,
  Stream<DuplicateScanProgress> Function()? duplicateSource,
  bool permission = true,
}) {
  final log = calls ?? Calls();
  return CategoryScanner(
    device: device,
    cache: cache,
    requestPermission: () async => permission,
    screenshots: screenshotSource ?? () => screenshotStream(screenshots, log),
    duplicates: duplicateSource ?? () => duplicateStream(duplicates, log),
    blurry: () => blurryStream(blurry, log),
    videoBatches: videos ?? () => videoStream(const [], log),
  );
}

Future<CategorySummaryCache> memoryCache() async => CategorySummaryCache();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(KeptMediaService.resetInstance);

  test('publishes cached summaries before scanning', () async {
    final cache = await memoryCache();
    final cached = CategorySummary(
      id: CategoryId.screenshots,
      count: 5,
      bytes: 500,
      updatedAt: DateTime(2026),
    );
    await cache.save(cached);
    final calls = Calls();
    final scanner = scannerWith(
      device: FakeDevice(),
      cache: cache,
      calls: calls,
    );

    final run = scanner.start();

    expect(scanner.summaries.value[CategoryId.screenshots], cached);
    expect(calls.names, isEmpty);
    await run;
    scanner.dispose();
  });

  test('pause stops between batches and resume continues without repeating '
      'work', () async {
    var produced = 0;
    Stream<ScreenshotScanProgress> batches() async* {
      final items = <MediaItem>[];
      for (var i = 0; i < 6; i++) {
        produced++;
        items.add(item(photo('s$i')));
        yield ScreenshotScanProgress(
          current: i + 1,
          total: 6,
          groups: {
            ScreenshotAge.lastWeek: ScreenshotGroup(
              age: ScreenshotAge.lastWeek,
              items: List.of(items),
            ),
          },
        );
      }
    }

    final device = FakeDevice({for (var i = 0; i < 6; i++) 's$i': 10});
    final scanner = scannerWith(
      device: device,
      cache: await memoryCache(),
      screenshotSource: batches,
    );

    final run = scanner.start();
    while (produced < 1) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
    scanner.pause();
    await Future.delayed(const Duration(milliseconds: 100));
    final whilePaused = produced;
    await Future.delayed(const Duration(milliseconds: 200));

    expect(produced, whilePaused);
    expect(produced, lessThan(6));
    expect(scanner.isScanning.value, isTrue);

    scanner.resume();
    await run;

    expect(produced, 6);
    final summary = scanner.summaries.value[CategoryId.screenshots]!;
    expect(summary.count, 6);
    expect(summary.bytes, 60);
    expect(
      device.sizeCalls.expand((ids) => ids).where((id) => id.startsWith('s')),
      hasLength(6),
    );
    expect(scanner.isScanning.value, isFalse);
    scanner.dispose();
  });

  test('app lifecycle pauses and resumes the scan', () async {
    var produced = 0;
    Stream<ScreenshotScanProgress> batches() async* {
      for (var i = 0; i < 20; i++) {
        produced++;
        yield ScreenshotScanProgress(current: i, total: 20, groups: const {});
      }
    }

    final scanner = scannerWith(
      device: FakeDevice(),
      cache: await memoryCache(),
      screenshotSource: batches,
    );

    final run = scanner.start();
    while (produced < 1) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
    scanner.didChangeAppLifecycleState(AppLifecycleState.inactive);
    scanner.didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future.delayed(const Duration(milliseconds: 100));
    final whilePaused = produced;
    await Future.delayed(const Duration(milliseconds: 150));
    expect(produced, whilePaused);
    expect(produced, lessThan(20));

    scanner.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await run;
    expect(produced, 20);
    scanner.dispose();
  });

  test('serious thermal stops the scan and keeps partial results', () async {
    final calls = Calls();
    final videoGate = Completer<void>();
    final device = FakeDevice({'s1': 7, 'v1': 200 * mb});
    Stream<List<AssetEntity>> videos() async* {
      calls.names.add('videos');
      yield [video('v1')];
      await videoGate.future;
      yield [video('v2')];
    }

    final scanner = scannerWith(
      device: device,
      cache: await memoryCache(),
      calls: calls,
      screenshots: [photo('s1')],
      videos: videos,
    );

    final run = scanner.start();
    while (scanner.summaries.value[CategoryId.largeVideos] == null) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
    device.thermal.add(ThermalLevel.serious);
    await run;
    videoGate.complete();

    expect(scanner.isScanning.value, isFalse);
    expect(scanner.summaries.value[CategoryId.screenshots]!.bytes, 7);
    expect(scanner.summaries.value[CategoryId.largeVideos]!.count, 1);
    expect(calls.names, ['screenshots', 'videos']);
    scanner.dispose();
  });

  test('large videos only counts videos of 100 MB or more', () async {
    final device = FakeDevice({
      'small': 99 * mb,
      'edge': 100 * mb,
      'big': 300 * mb,
    });
    final calls = Calls();
    final scanner = scannerWith(
      device: device,
      cache: await memoryCache(),
      videos: () => videoStream([
        video('small'),
        video('edge'),
        video('big'),
        video('cloud'),
      ], calls),
    );

    await scanner.start();

    final summary = scanner.summaries.value[CategoryId.largeVideos]!;
    expect(summary.count, 2);
    expect(summary.bytes, 400 * mb);
    expect(summary.coverAssetId, 'big');
    final list = await scanner.largeVideos().last;
    expect(list.map((v) => v.item.asset.id), ['big', 'edge']);
    expect(list.map((v) => v.bytes), [300 * mb, 100 * mb]);
    scanner.dispose();
  });

  test('large videos come from the finished scan even while held', () async {
    final calls = Calls();
    final scanner = scannerWith(
      device: FakeDevice({'big': 300 * mb}),
      cache: await memoryCache(),
      calls: calls,
      videos: () => videoStream([video('big')], calls),
    );
    await scanner.start();
    scanner.hold();

    final list = await scanner.largeVideos().first;

    expect(list.map((v) => v.item.asset.id), ['big']);
    expect(calls.names.where((name) => name == 'videos'), hasLength(1));
    scanner.dispose();
  });

  test('deleted large videos leave the in-memory result', () async {
    final scanner = scannerWith(
      device: FakeDevice({'a': 200 * mb, 'b': 300 * mb}),
      cache: await memoryCache(),
      videos: () => videoStream([video('a'), video('b')], Calls()),
    );
    await scanner.start();

    scanner.forgetLargeVideos({'b'});

    final list = await scanner.largeVideos().first;
    expect(list.map((v) => v.item.asset.id), ['a']);
    scanner.dispose();
  });

  test('without a scan result large videos arrive batch by batch', () async {
    final batches = StreamController<List<AssetEntity>>();
    final scanner = scannerWith(
      device: FakeDevice({'a': 200 * mb, 'b': 300 * mb}),
      cache: await memoryCache(),
      videos: () => batches.stream,
    );
    final received = <List<String>>[];
    final done = scanner.largeVideos().listen(
      (list) => received.add([for (final v in list) v.item.asset.id]),
    );

    batches.add([video('a')]);
    await pumpEventQueue();
    expect(received, [
      ['a'],
    ]);
    batches.add([video('b')]);
    unawaited(batches.close());
    await done.asFuture<void>();
    expect(received.last, ['b', 'a']);
    scanner.dispose();
  });

  test('duplicates bytes counts only suggested deletions', () async {
    final device = FakeDevice({'keep': 10, 'copy': 20, 'fav': 30});
    final cache = await memoryCache();
    final scanner = scannerWith(
      device: device,
      cache: cache,
      duplicates: [
        DuplicateGroup(
          items: [
            item(photo('keep')),
            item(photo('copy')),
            item(photo('fav', favorite: true)),
          ],
        ),
      ],
    );

    await scanner.start();

    final summary = scanner.summaries.value[CategoryId.duplicates]!;
    expect(summary.count, 1);
    expect(summary.bytes, 20);
    expect(summary.coverAssetId, 'copy');
    expect(cache.all()[CategoryId.duplicates], summary);
    scanner.dispose();
  });

  test('favorites are never counted in any category', () async {
    final calls = Calls();
    final device = FakeDevice({
      's': 1,
      'sFav': 2,
      'b': 3,
      'bFav': 4,
      'v': 200 * mb,
      'vFav': 300 * mb,
    });
    final scanner = scannerWith(
      device: device,
      cache: await memoryCache(),
      calls: calls,
      screenshots: [photo('sFav', favorite: true), photo('s')],
      blurry: [photo('bFav', favorite: true), photo('b')],
      videos: () =>
          videoStream([video('vFav', favorite: true), video('v')], calls),
    );

    await scanner.start();

    final summaries = scanner.summaries.value;
    expect(summaries[CategoryId.screenshots]!.count, 1);
    expect(summaries[CategoryId.screenshots]!.bytes, 1);
    expect(summaries[CategoryId.blurry]!.count, 1);
    expect(summaries[CategoryId.blurry]!.bytes, 3);
    expect(summaries[CategoryId.largeVideos]!.count, 1);
    expect(summaries[CategoryId.largeVideos]!.bytes, 200 * mb);
    expect(summaries[CategoryId.largeVideos]!.coverAssetId, 'v');
    final list = await scanner.largeVideos().last;
    expect(list.map((v) => v.item.asset.id), ['v']);
    scanner.dispose();
  });

  test('a source that ends with an error publishes partial results but does '
      'not overwrite the cache', () async {
    final cache = await memoryCache();
    Stream<ScreenshotScanProgress> failing() async* {
      yield ScreenshotScanProgress(
        current: 1,
        total: 2,
        groups: {
          ScreenshotAge.lastWeek: ScreenshotGroup(
            age: ScreenshotAge.lastWeek,
            items: [item(photo('s1'))],
          ),
        },
      );
      yield const ScreenshotScanProgress(
        current: 0,
        total: 0,
        groups: {},
        isComplete: true,
        error: 'boom',
      );
    }

    final scanner = scannerWith(
      device: FakeDevice({'s1': 5}),
      cache: cache,
      screenshotSource: failing,
    );

    await scanner.start();

    expect(scanner.summaries.value[CategoryId.screenshots]!.bytes, 5);
    expect(cache.all()[CategoryId.screenshots], isNull);
    expect(cache.all()[CategoryId.largeVideos], isNotNull);
    scanner.dispose();
  });

  test(
    'dispose while the owned cache opens does not touch notifiers',
    () async {
      final calls = Calls();
      final scanner = CategoryScanner(
        device: FakeDevice(),
        requestPermission: () async => true,
        screenshots: () => screenshotStream(const [], calls),
        duplicates: () => duplicateStream(const [], calls),
        blurry: () => blurryStream(const [], calls),
        videoBatches: () => videoStream(const [], calls),
      );

      final run = scanner.start();
      scanner.dispose();
      await run;

      expect(calls.names, isEmpty);
    },
  );

  test('denied permission flags it and scans nothing', () async {
    final calls = Calls();
    final scanner = scannerWith(
      device: FakeDevice(),
      cache: await memoryCache(),
      calls: calls,
      permission: false,
    );

    await scanner.start();

    expect(scanner.permissionDenied.value, isTrue);
    expect(calls.names, isEmpty);
    expect(scanner.isScanning.value, isFalse);
    scanner.dispose();
  });

  test('hold stops progress, lifecycle resume keeps it held and release '
      'continues', () async {
    var produced = 0;
    Stream<ScreenshotScanProgress> batches() async* {
      for (var i = 0; i < 20; i++) {
        produced++;
        yield ScreenshotScanProgress(current: i, total: 20, groups: const {});
      }
    }

    final scanner = scannerWith(
      device: FakeDevice(),
      cache: await memoryCache(),
      screenshotSource: batches,
    );

    final run = scanner.start();
    while (produced < 1) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
    scanner.hold();
    await Future.delayed(const Duration(milliseconds: 100));
    final whileHeld = produced;
    scanner.didChangeAppLifecycleState(AppLifecycleState.inactive);
    scanner.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await Future.delayed(const Duration(milliseconds: 150));
    expect(produced, whileHeld);
    expect(produced, lessThan(20));
    expect(scanner.isScanning.value, isTrue);

    scanner.release();
    await run;
    expect(produced, 20);
    scanner.dispose();
  });

  test('rescan scans only that category', () async {
    final calls = Calls();
    final scanner = scannerWith(
      device: FakeDevice({'s1': 5}),
      cache: await memoryCache(),
      calls: calls,
      screenshots: [photo('s1')],
    );
    await scanner.start();
    calls.names.clear();

    await scanner.rescan(CategoryId.screenshots);

    expect(calls.names, ['screenshots']);
    scanner.dispose();
  });

  test(
    'rescan during a running scan runs after it instead of in parallel',
    () async {
      final calls = Calls();
      final gate = Completer<void>();
      Stream<DuplicateScanProgress> gated() async* {
        calls.names.add('duplicates');
        await gate.future;
        yield const DuplicateScanProgress(
          current: 0,
          total: 0,
          isComplete: true,
        );
      }

      final scanner = scannerWith(
        device: FakeDevice(),
        cache: await memoryCache(),
        calls: calls,
        duplicateSource: gated,
      );
      final run = scanner.start();
      while (!calls.names.contains('duplicates')) {
        await Future.delayed(const Duration(milliseconds: 5));
      }

      final second = scanner.rescan(CategoryId.screenshots);
      await second;
      expect(calls.names.where((n) => n == 'screenshots'), hasLength(1));

      gate.complete();
      await run;
      expect(calls.names, [
        'screenshots',
        'videos',
        'duplicates',
        'blurry',
        'screenshots',
      ]);
      scanner.dispose();
    },
  );

  test(
    'a photo in duplicates and blurry counts once in freeable bytes',
    () async {
      final cache = await memoryCache();
      final scanner = scannerWith(
        device: FakeDevice({'keep': 10, 'shared': 20, 's': 5}),
        cache: cache,
        screenshots: [photo('s')],
        duplicates: [
          DuplicateGroup(items: [item(photo('keep')), item(photo('shared'))]),
        ],
        blurry: [photo('shared')],
      );

      await scanner.start();

      expect(scanner.summaries.value[CategoryId.duplicates]!.bytes, 20);
      expect(scanner.summaries.value[CategoryId.blurry]!.bytes, 20);
      expect(scanner.freeableBytes.value, 25);
      expect(cache.freeableBytes, 25);
      scanner.dispose();
    },
  );

  test(
    'iCloud bytes are summed per category and counted once in freeable',
    () async {
      final cache = await memoryCache();
      final scanner = scannerWith(
        device: FakeDevice(
          {'keep': 1, 'shared': 2, 'local': 4},
          {'shared': 100, 'cloudOnly': 300, 'clip': 150 * mb},
        ),
        cache: cache,
        screenshots: [photo('local'), photo('cloudOnly')],
        duplicates: [
          DuplicateGroup(items: [item(photo('keep')), item(photo('shared'))]),
        ],
        blurry: [photo('shared'), photo('fav', favorite: true)],
        videos: () => videoStream([video('clip')], Calls()),
      );

      await scanner.start();

      final summaries = scanner.summaries.value;
      expect(summaries[CategoryId.screenshots]!.bytes, 4);
      expect(summaries[CategoryId.screenshots]!.cloudBytes, 300);
      expect(summaries[CategoryId.duplicates]!.cloudBytes, 100);
      expect(summaries[CategoryId.blurry]!.cloudBytes, 100);
      expect(summaries[CategoryId.largeVideos]!.count, 1);
      expect(summaries[CategoryId.largeVideos]!.cloudBytes, 150 * mb);
      expect(scanner.freeableBytes.value, 6);
      expect(scanner.freeableCloudBytes.value, 400 + 150 * mb);
      expect(cache.freeableCloudBytes, 400 + 150 * mb);
      final videos = await scanner.largeVideos().last;
      expect(videos.single.cloudBytes, 150 * mb);
      scanner.dispose();
    },
  );

  test(
    'scan progress follows the current category and clears at the end',
    () async {
      final shots = StreamController<ScreenshotScanProgress>();
      final scanner = scannerWith(
        device: FakeDevice(),
        cache: await memoryCache(),
        screenshotSource: () => shots.stream,
      );
      expect(scanner.scanProgress.value, isNull);

      final run = scanner.start();
      shots.add(
        const ScreenshotScanProgress(current: 40, total: 100, groups: {}),
      );
      await pumpEventQueue();
      final progress = scanner.scanProgress.value!;
      expect(progress.category, CategoryId.screenshots);
      expect(progress.done, 40);
      expect(progress.total, 100);
      expect(progress.paused, isFalse);

      await shots.close();
      await run;
      expect(scanner.scanProgress.value, isNull);
      scanner.dispose();
    },
  );

  test('a thermal stop leaves a paused progress', () async {
    final device = FakeDevice();
    final shots = StreamController<ScreenshotScanProgress>();
    final scanner = scannerWith(
      device: device,
      cache: await memoryCache(),
      screenshotSource: () => shots.stream,
    );

    final run = scanner.start();
    shots.add(const ScreenshotScanProgress(current: 1, total: 9, groups: {}));
    await pumpEventQueue();
    device.thermal.add(ThermalLevel.serious);
    await run;

    expect(scanner.scanProgress.value!.paused, isTrue);
    scanner.dispose();
    await shots.close();
  });

  test(
    'freeable is known from the cache or once every category is done',
    () async {
      final shots = StreamController<ScreenshotScanProgress>();
      final slow = scannerWith(
        device: FakeDevice(),
        cache: await memoryCache(),
        screenshotSource: () => shots.stream,
      );
      final run = slow.start();
      await pumpEventQueue();
      expect(slow.freeableKnown.value, isFalse);
      await shots.close();
      await run;
      expect(slow.freeableKnown.value, isTrue);

      final cache = await memoryCache();
      await cache.saveFreeable(5);
      final cached = scannerWith(device: FakeDevice(), cache: cache);
      final cachedRun = cached.start();
      await pumpEventQueue();
      expect(cached.freeableKnown.value, isTrue);
      await cachedRun;
      slow.dispose();
      cached.dispose();
    },
  );

  test('cached freeable bytes show before scanning', () async {
    final cache = await memoryCache();
    await cache.saveFreeable(777);
    final scanner = scannerWith(device: FakeDevice(), cache: cache);

    final run = scanner.start();
    await Future<void>.delayed(Duration.zero);
    expect(scanner.freeableBytes.value, 777);
    await run;
    expect(scanner.freeableBytes.value, 0);
    scanner.dispose();
  });

  test('thermal stop restarts once on the next nominal or fair event and '
      'keeps published summaries', () async {
    final calls = Calls();
    final videoGate = Completer<void>();
    final device = FakeDevice({'s1': 7, 'v1': 200 * mb});
    var videoRuns = 0;
    Stream<List<AssetEntity>> videos() async* {
      calls.names.add('videos');
      videoRuns++;
      yield [video('v1')];
      if (videoRuns == 1) await videoGate.future;
    }

    final scanner = scannerWith(
      device: device,
      cache: await memoryCache(),
      calls: calls,
      screenshots: [photo('s1')],
      videos: videos,
    );

    final run = scanner.start();
    while (scanner.summaries.value[CategoryId.largeVideos] == null) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
    device.thermal.add(ThermalLevel.serious);
    await run;
    videoGate.complete();
    expect(scanner.isScanning.value, isFalse);
    expect(scanner.summaries.value[CategoryId.screenshots]!.bytes, 7);

    device.thermal.add(ThermalLevel.serious);
    await Future.delayed(const Duration(milliseconds: 20));
    expect(scanner.isScanning.value, isFalse);

    device.thermal.add(ThermalLevel.fair);
    await Future.delayed(const Duration(milliseconds: 20));
    while (scanner.isScanning.value) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
    expect(calls.names, [
      'screenshots',
      'videos',
      'screenshots',
      'videos',
      'duplicates',
      'blurry',
    ]);
    expect(scanner.summaries.value[CategoryId.screenshots]!.bytes, 7);

    device.thermal.add(ThermalLevel.nominal);
    await Future.delayed(const Duration(milliseconds: 20));
    expect(calls.names, hasLength(6));
    scanner.dispose();
  });
}
