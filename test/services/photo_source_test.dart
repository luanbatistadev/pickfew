import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:pickfew/services/photo_source.dart';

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
      if (call.method != 'thumbnail') return null;
      return {'data': Uint8List.fromList([7]), 'degraded': true};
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
      final args = Map.of(deviceCalls.single.arguments as Map);
      expect(args.remove('token'), isA<String>());
      expect(args, {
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

    final bytes = await zoomImageData(asset, const ThumbnailSize(800, 600));

    expect(bytes, [7]);
    final args = deviceCalls.single.arguments as Map;
    expect(args['width'], 800);
    expect(args['height'], 600);
    expect(args['allowNetwork'], isTrue);
    expect(photoCalls, isEmpty);
  });

  test('a local thumbnail reports whether it is the final rendition', () async {
    useNativeThumbnails = true;
    messenger.setMockMethodCallHandler(deviceChannel, (call) async {
      return {'data': Uint8List.fromList([5]), 'degraded': false};
    });

    final thumbnail = await localThumbnail(asset, const ThumbnailSize(64, 64));

    expect(thumbnail?.bytes, [5]);
    expect(thumbnail?.degraded, isFalse);
  });

  test('a disposed cell cancels its local request by token', () async {
    useNativeThumbnails = true;
    final pending = Completer<Object?>();
    messenger.setMockMethodCallHandler(deviceChannel, (call) {
      deviceCalls.add(call);
      if (call.method == 'thumbnail') return pending.future;
      return Future.value();
    });
    final cancel = Completer<void>();

    final result = localThumbnail(
      asset,
      const ThumbnailSize(64, 64),
      cancelled: cancel.future,
    );
    await Future<void>.delayed(Duration.zero);
    cancel.complete();
    await Future<void>.delayed(Duration.zero);
    pending.complete(null);

    expect(await result, isNull);
    expect(deviceCalls.last.method, 'cancelThumbnail');
    expect(
      deviceCalls.last.arguments,
      (deviceCalls.first.arguments as Map)['token'],
    );
  });

  test('closing the zoom cancels its sharp request', () async {
    useNativeThumbnails = true;
    final pending = Completer<Object?>();
    messenger.setMockMethodCallHandler(deviceChannel, (call) {
      deviceCalls.add(call);
      if (call.method == 'thumbnail') return pending.future;
      return Future.value();
    });
    final closed = Completer<void>();

    final result = zoomImageData(
      asset,
      const ThumbnailSize(800, 600),
      cancelled: closed.future,
    );
    await Future<void>.delayed(Duration.zero);
    closed.complete();
    await Future<void>.delayed(Duration.zero);
    pending.complete(null);

    expect(await result, isNull);
    expect(deviceCalls.map((call) => call.method), [
      'thumbnail',
      'cancelThumbnail',
    ]);
  });

  test('sharp thumbnails allow the network and cancel by token', () async {
    useNativeThumbnails = true;
    final pending = Completer<Object?>();
    messenger.setMockMethodCallHandler(deviceChannel, (call) {
      deviceCalls.add(call);
      if (call.method == 'thumbnail') return pending.future;
      return Future.value();
    });
    final cancel = Completer<void>();

    final result = sharpThumbnailData(
      asset,
      const ThumbnailSize(1024, 768),
      cancelled: cancel.future,
    );
    await Future<void>.delayed(Duration.zero);
    cancel.complete();
    await Future<void>.delayed(Duration.zero);
    pending.complete(null);

    expect(await result, isNull);
    final args = deviceCalls.first.arguments as Map;
    expect(deviceCalls.first.method, 'thumbnail');
    expect(args['allowNetwork'], isTrue);
    expect(args['allowDegraded'], isFalse);
    expect(deviceCalls.last.method, 'cancelThumbnail');
    expect(deviceCalls.last.arguments, args['token']);
  });

  test('a finished sharp thumbnail is not cancelled afterwards', () async {
    useNativeThumbnails = true;
    final cancel = Completer<void>();

    await sharpThumbnailData(
      asset,
      const ThumbnailSize(256, 256),
      cancelled: cancel.future,
    );
    cancel.complete();
    await Future<void>.delayed(Duration.zero);

    expect(deviceCalls.map((call) => call.method), ['thumbnail']);
  });

  test('without native thumbnails the sharp stage loads nothing', () async {
    final bytes = await sharpThumbnailData(
      asset,
      const ThumbnailSize(256, 256),
    );

    expect(bytes, isNull);
    expect(deviceCalls, isEmpty);
    expect(photoCalls, isEmpty);
  });

  test('analysis thumbnails never allow the network', () async {
    useNativeThumbnails = true;
    await localThumbnailData(asset, const ThumbnailSize(64, 64));
    await localThumbnailData(
      asset,
      const ThumbnailSize(64, 64),
      allowDegraded: false,
    );

    expect(deviceCalls, hasLength(2));
    for (final call in deviceCalls) {
      expect((call.arguments as Map)['allowNetwork'], isNot(true));
    }
  });

  test('without native thumbnails a non-local photo loads nothing', () async {
    useNativeThumbnails = false;

    final bytes = await localThumbnailData(asset, const ThumbnailSize(64, 64));

    expect(bytes, isNull);
    expect(deviceCalls, isEmpty);
    expect(photoCalls, ['isLocallyAvailable']);
  });
}
