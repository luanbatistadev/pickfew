import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:swipe/services/kept_media_service.dart';
import 'package:swipe/services/screenshot_detector_service.dart';

class FakeAlbum extends AssetPathEntity {
  FakeAlbum(this.assets, {super.name = 'Screenshots', super.albumTypeEx})
    : super(id: name);

  final List<AssetEntity> assets;

  @override
  Future<int> get assetCountAsync async => assets.length;

  @override
  Future<List<AssetEntity>> getAssetListRange({
    required int start,
    required int end,
  }) async => assets.sublist(start, end.clamp(0, assets.length));
}

AssetEntity shot(String id, {bool favorite = false}) => AssetEntity(
  id: id,
  typeInt: 1,
  width: 10,
  height: 10,
  isFavorite: favorite,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(KeptMediaService.resetInstance);

  test('never lists a favorite screenshot', () async {
    final service = ScreenshotDetectorService(
      albums: () async => [
        FakeAlbum([shot('fav', favorite: true), shot('plain')]),
      ],
    );

    final last = await service.detectScreenshotsStream().last;

    final ids = [
      for (final group in last.groups.values)
        for (final item in group.items) item.asset.id,
    ];
    expect(ids, ['plain']);
    expect(last.error, isNull);
  });

  test(
    'finds the screenshots smart album whatever its localized name',
    () async {
      final service = ScreenshotDetectorService(
        albums: () async => [
          FakeAlbum([shot('IMG_1'), shot('IMG_2')], name: 'Recientes'),
          FakeAlbum(
            [shot('IMG_3')],
            name: 'Capturas de pantalla',
            albumTypeEx: const AlbumType(
              darwin: DarwinAlbumType(
                subtype: PMDarwinAssetCollectionSubtype.smartAlbumScreenshots,
              ),
            ),
          ),
        ],
      );

      final last = await service.detectScreenshotsStream().last;

      final ids = [
        for (final group in last.groups.values)
          for (final item in group.items) item.asset.id,
      ];
      expect(ids, ['IMG_3']);
    },
  );
}
