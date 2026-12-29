import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:swipe/services/photo_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const deviceChannel = MethodChannel('pickfew/device');
  const photoChannel = MethodChannel('com.fluttercandies/photo_manager');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final asset = AssetEntity(id: 'cloud', typeInt: 1, width: 10, height: 10);
  final deviceCalls = <MethodCall>[];
  final photoCalls = <String>[];

  setUp(() {
    deviceCalls.clear();
    photoCalls.clear();
    messenger.setMockMethodCallHandler(deviceChannel, (call) async {
      deviceCalls.add(call);
      return Uint8List.fromList([7]);
    });
    messenger.setMockMethodCallHandler(photoChannel, (call) async {
      photoCalls.add(call.method);
      if (call.method == 'isLocallyAvailable') return false;
      return Uint8List.fromList([9]);
    });
  });

  tearDown(() {
    useNativeThumbnails = false;
    messenger.setMockMethodCallHandler(deviceChannel, null);
    messenger.setMockMethodCallHandler(photoChannel, null);
  });

  test(
    'native thumbnails load iCloud-optimized photos through the channel',
    () async {
      useNativeThumbnails = true;

      final bytes = await localThumbnailData(
        asset,
        const ThumbnailSize(64, 32),
      );

      expect(bytes, [7]);
      expect(deviceCalls.single.method, 'thumbnail');
      expect(deviceCalls.single.arguments, {
        'id': 'cloud',
        'width': 64,
        'height': 32,
        'allowDegraded': true,
      });
      expect(photoCalls, isEmpty);
    },
  );

  test('native zoom uses the channel with the requested size', () async {
    useNativeThumbnails = true;

    final bytes = await localZoomData(asset, const ThumbnailSize(800, 600));

    expect(bytes, [7]);
    expect(deviceCalls.single.arguments, {
      'id': 'cloud',
      'width': 800,
      'height': 600,
      'allowDegraded': true,
    });
    expect(photoCalls, isEmpty);
  });

  test('without native thumbnails a non-local photo loads nothing', () async {
    useNativeThumbnails = false;

    final bytes = await localThumbnailData(asset, const ThumbnailSize(64, 64));

    expect(bytes, isNull);
    expect(deviceCalls, isEmpty);
    expect(photoCalls, ['isLocallyAvailable']);
  });

  test(
    'analysis thumbnails from the photo source refuse degraded renditions',
    () async {
      useNativeThumbnails = true;
      final source = DevicePhotoSource();

      await source.localThumbnail(asset);
      await source.verificationThumbnail(asset);

      expect(
        deviceCalls.map((call) => (call.arguments as Map)['allowDegraded']),
        [false, false],
      );
    },
  );
}
