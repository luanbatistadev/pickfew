import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swipe/models/media_item.dart';
import 'package:swipe/services/duplicate_detector_service.dart';
import 'package:swipe/services/kept_media_service.dart';
import 'package:swipe/services/photo_hash_cache.dart';
import 'package:swipe/services/photo_source.dart';

Uint8List noisePng(int seed) {
  final random = Random(seed);
  final image = img.Image(width: 64, height: 64);
  for (var y = 0; y < 64; y += 8) {
    for (var x = 0; x < 64; x += 8) {
      final v = random.nextInt(256);
      for (var dy = 0; dy < 8; dy++) {
        for (var dx = 0; dx < 8; dx++) {
          image.setPixelRgb(x + dx, y + dy, v, v, v);
        }
      }
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

AssetEntity asset(
  String id, {
  int width = 100,
  int height = 100,
  bool favorite = false,
}) {
  return AssetEntity(
    id: id,
    typeInt: 1,
    width: width,
    height: height,
    modifiedDateSecond: 1000,
    isFavorite: favorite,
  );
}

class FakePhotoSource implements PhotoSource {
  final List<AssetEntity> assets;
  final Map<String, Uint8List?> thumbnails;
  final Map<String, int> sizes;
  final List<String> thumbnailCalls = [];

  FakePhotoSource(this.assets, this.thumbnails, {this.sizes = const {}});

  @override
  Future<int> count() async => assets.length;

  @override
  Future<List<AssetEntity>> range(int start, int end) async =>
      assets.sublist(start, end);

  @override
  Future<Uint8List?> localThumbnail(AssetEntity asset) async {
    thumbnailCalls.add(asset.id);
    return thumbnails[asset.id];
  }

  @override
  Future<int> localFileSize(AssetEntity asset) async => sizes[asset.id] ?? 0;
}

Future<List<DuplicateScanProgress>> scan(DuplicateDetectorService service) {
  return service.detectDuplicatesStream().toList();
}

void main() {
  late PhotoHashCache cache;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    KeptMediaService.resetInstance();
    cache = PhotoHashCache();
    await cache.initWithDatabase(
      await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      ),
    );
  });

  test(
    'groups photos with the same thumbnail and leaves the different one out',
    () async {
      final source = FakePhotoSource(
        [asset('a'), asset('b'), asset('c')],
        {'a': noisePng(1), 'b': noisePng(1), 'c': noisePng(2)},
      );

      final events = await scan(
        DuplicateDetectorService(source: source, cache: cache),
      );

      final groups = events
          .map((e) => e.newGroup)
          .whereType<DuplicateGroup>()
          .toList();
      expect(groups, hasLength(1));
      expect(groups.first.items.map((i) => i.asset.id).toSet(), {'a', 'b'});
      expect(events.last.isComplete, isTrue);
      expect(events.last.error, isNull);
    },
  );

  test(
    'photo without a local thumbnail never appears and the scan completes',
    () async {
      final source = FakePhotoSource(
        [asset('a'), asset('b')],
        {'a': noisePng(1), 'b': null},
      );

      final events = await scan(
        DuplicateDetectorService(source: source, cache: cache),
      );

      expect(events.where((e) => e.newGroup != null), isEmpty);
      expect(events.last.isComplete, isTrue);
      expect(events.last.error, isNull);
    },
  );

  test('kept photos are ignored', () async {
    final kept = KeptMediaService();
    await kept.addKept('b');
    final source = FakePhotoSource(
      [asset('a'), asset('b')],
      {'a': noisePng(1), 'b': noisePng(1)},
    );

    final events = await scan(
      DuplicateDetectorService(source: source, cache: cache),
    );

    expect(events.where((e) => e.newGroup != null), isEmpty);
    expect(source.thumbnailCalls, ['a']);
  });

  test('keeper is first and total size sums local sizes', () async {
    final source = FakePhotoSource(
      [asset('a'), asset('b', width: 200, height: 200)],
      {'a': noisePng(1), 'b': noisePng(1)},
      sizes: {'a': 10, 'b': 30},
    );

    final events = await scan(
      DuplicateDetectorService(source: source, cache: cache),
    );

    final group = events.firstWhere((e) => e.newGroup != null).newGroup!;
    expect(group.items.first.asset.id, 'b');
    expect(group.totalSize, 40);
  });

  test('chooseKeeper prefers favorite over resolution', () {
    final items = [
      MediaItem.fromAsset(asset('big', width: 400, height: 400)),
      MediaItem.fromAsset(asset('fav', favorite: true)),
    ];
    expect(chooseKeeper(items).asset.id, 'fav');
  });

  test('chooseKeeper prefers more pixels without favorite', () {
    final items = [
      MediaItem.fromAsset(asset('small')),
      MediaItem.fromAsset(asset('big', width: 400, height: 400)),
    ];
    expect(chooseKeeper(items).asset.id, 'big');
  });

  test('chooseKeeper uses size only as last tie-break', () {
    final items = [
      MediaItem.fromAsset(asset('x')),
      MediaItem.fromAsset(asset('y')),
    ];
    expect(chooseKeeper(items, sizes: {'x': 1, 'y': 5}).asset.id, 'y');
  });

  test('second scan reads hashes from the cache', () async {
    final source = FakePhotoSource(
      [asset('a'), asset('b')],
      {'a': noisePng(1), 'b': noisePng(1)},
    );
    final service = DuplicateDetectorService(source: source, cache: cache);

    await scan(service);
    expect(source.thumbnailCalls, hasLength(2));

    final events = await scan(service);

    expect(source.thumbnailCalls, hasLength(2));
    expect(events.where((e) => e.newGroup != null), hasLength(1));
  });
}
