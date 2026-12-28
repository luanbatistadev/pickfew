import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';
import 'package:swipe/services/blur_detection_service.dart';
import 'package:swipe/services/kept_media_service.dart';
import 'package:swipe/services/photo_source.dart';

class ListPhotoSource implements PhotoSource {
  final List<AssetEntity> assets;

  ListPhotoSource(this.assets);

  @override
  Future<int> count() async => assets.length;

  @override
  Future<List<AssetEntity>> range(int start, int end) async =>
      assets.sublist(start, end);

  @override
  Future<Uint8List?> localThumbnail(AssetEntity asset) async => null;

  @override
  Future<Uint8List?> verificationThumbnail(AssetEntity asset) async => null;
}

AssetEntity photo(String id, {bool favorite = false}) => AssetEntity(
  id: id,
  typeInt: 1,
  width: 100,
  height: 100,
  isFavorite: favorite,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.fluttercandies/photo_manager');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final flatPng = Uint8List.fromList(
    img.encodePng(img.Image(width: 100, height: 100)),
  );

  setUp(KeptMediaService.resetInstance);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('never loads a thumbnail for a photo that is not local', () async {
    final thumbnailCalls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      final id = (call.arguments as Map)['id'] as String;
      if (call.method == 'isLocallyAvailable') return id == 'local';
      if (call.method == 'getThumb') {
        thumbnailCalls.add(id);
        return flatPng;
      }
      return null;
    });

    final service = BlurDetectionService(
      source: ListPhotoSource([photo('local'), photo('cloud')]),
    );
    final last = await service.detectBlurryPhotosStream().last;

    expect(thumbnailCalls, ['local']);
    expect(last.blurryPhotos.map((p) => p.item.asset.id), ['local']);
    expect(last.isComplete, isTrue);
  });

  test('never suggests a favorite photo', () async {
    final thumbnailCalls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      final id = (call.arguments as Map)['id'] as String;
      if (call.method == 'isLocallyAvailable') return true;
      if (call.method == 'getThumb') {
        thumbnailCalls.add(id);
        return flatPng;
      }
      return null;
    });

    final service = BlurDetectionService(
      source: ListPhotoSource([photo('fav', favorite: true), photo('plain')]),
    );
    final last = await service.detectBlurryPhotosStream().last;

    expect(thumbnailCalls, ['plain']);
    expect(last.blurryPhotos.map((p) => p.item.asset.id), ['plain']);
  });
}
