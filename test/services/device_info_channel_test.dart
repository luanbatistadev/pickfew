import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swipe/services/device_info_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('pickfew/device');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final deviceInfo = DeviceInfoChannel();

  void mockMethods(Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (call) async => handler(call));
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('storage parses total and free', () async {
    mockMethods((_) => {'total': 256000000000, 'free': 58000000000});

    final storage = await deviceInfo.storage();

    expect(storage.totalBytes, 256000000000);
    expect(storage.freeBytes, 58000000000);
    expect(storage.usedBytes, 198000000000);
  });

  test('localFileSizes casts values to int and keeps only returned ids',
      () async {
    Object? sentArgs;
    mockMethods((call) {
      sentArgs = call.arguments;
      return {'a': 1200, 'c': 3400};
    });

    final sizes = await deviceInfo.localFileSizes(['a', 'b', 'c']);

    expect(sentArgs, ['a', 'b', 'c']);
    expect(sizes, {'a': 1200, 'c': 3400});
    expect(sizes.containsKey('b'), isFalse);
  });

  test('fileSizes reads local and iCloud maps from one call', () async {
    final methods = <String>[];
    mockMethods((call) {
      methods.add(call.method);
      return {
        'local': {'a': 10},
        'cloud': {'b': 20},
      };
    });

    final sizes = await deviceInfo.fileSizes(['a', 'b']);

    expect(methods, ['fileSizes']);
    expect(sizes.local, {'a': 10});
    expect(sizes.cloud, {'b': 20});
  });

  test('fileSizes is empty without a native side', () async {
    final sizes = await deviceInfo.fileSizes(['a']);

    expect(sizes.local, isEmpty);
    expect(sizes.cloud, isEmpty);
  });

  test('galleryBytes reads photos and videos', () async {
    mockMethods((_) => {'photos': 1000, 'videos': 5000});

    final bytes = await deviceInfo.galleryBytes();

    expect(bytes.photoBytes, 1000);
    expect(bytes.videoBytes, 5000);
  });

  test(
      'thermalLevel maps serious to ThermalLevel.serious and unknown strings to nominal',
      () async {
    mockMethods((_) => 'serious');
    expect(await deviceInfo.thermalLevel(), ThermalLevel.serious);

    mockMethods((_) => 'melting');
    expect(await deviceInfo.thermalLevel(), ThermalLevel.nominal);
  });

  test('longVideos sends the limit and returns ids in order', () async {
    Object? sentArgs;
    mockMethods((call) {
      sentArgs = call.arguments;
      return ['long', 'short'];
    });

    expect(await deviceInfo.longVideos(300), ['long', 'short']);
    expect(sentArgs, 300);
  });

  test('longVideos is empty without a native side', () async {
    expect(await deviceInfo.longVideos(300), isEmpty);
  });

  test('thumbnail sends id and size and returns the bytes', () async {
    Object? sentArgs;
    String? sentMethod;
    mockMethods((call) {
      sentMethod = call.method;
      sentArgs = call.arguments;
      return Uint8List.fromList([1, 2, 3]);
    });

    final bytes = await deviceInfo.thumbnail('abc', 200, 300);

    expect(sentMethod, 'thumbnail');
    expect(sentArgs, {
      'id': 'abc',
      'width': 200,
      'height': 300,
      'allowDegraded': true,
    });
    expect(bytes, [1, 2, 3]);
  });

  test('thumbnail returns null on platform error or without native side', () async {
    mockMethods((_) => throw PlatformException(code: 'boom'));
    expect(await deviceInfo.thumbnail('abc', 10, 10), isNull);

    messenger.setMockMethodCallHandler(channel, null);
    expect(await deviceInfo.thumbnail('abc', 10, 10), isNull);
  });

  test('thumbnail for analysis refuses degraded renditions', () async {
    Object? sentArgs;
    mockMethods((call) {
      sentArgs = call.arguments;
      return null;
    });

    await deviceInfo.thumbnail('abc', 64, 64, allowDegraded: false);

    expect((sentArgs as Map)['allowDegraded'], isFalse);
  });

  test('storage falls back to zeros on PlatformException', () async {
    mockMethods((_) => throw PlatformException(code: 'boom'));

    final storage = await deviceInfo.storage();

    expect(storage.totalBytes, 0);
    expect(storage.freeBytes, 0);
    expect(storage.usedBytes, 0);
  });

  test('thermalChanges maps events from the event channel', () async {
    mockMethods((_) => 'nominal');
    messenger.setMockStreamHandler(
      const EventChannel('pickfew/device/thermal'),
      MockStreamHandler.inline(
        onListen: (_, sink) {
          sink.success('fair');
          sink.success('critical');
          sink.endOfStream();
        },
      ),
    );

    expect(
      await deviceInfo.thermalChanges().toList(),
      [ThermalLevel.fair, ThermalLevel.critical],
    );
  });

  test('thermalChanges emits nominal and ends on platform error', () async {
    mockMethods((_) => 'nominal');
    messenger.setMockStreamHandler(
      const EventChannel('pickfew/device/thermal'),
      MockStreamHandler.inline(
        onListen: (_, sink) {
          sink.success('serious');
          sink.error(code: 'boom');
          sink.success('critical');
        },
      ),
    );

    expect(
      await deviceInfo.thermalChanges().toList(),
      [ThermalLevel.serious, ThermalLevel.nominal],
    );
  });

  test('thermalChanges emits nominal and ends without a native side',
      () async {
    messenger.setMockStreamHandler(
      const EventChannel('pickfew/device/thermal'),
      null,
    );

    expect(await deviceInfo.thermalChanges().toList(), [ThermalLevel.nominal]);
  });

  test('only the video viewer asks for network access', () async {
    final calls = <MethodCall>[];
    mockMethods((call) {
      calls.add(call);
      return call.method == 'playableVideo' ? 'file:///v.mov' : null;
    });

    expect(await deviceInfo.playableVideoUrl('v'), 'file:///v.mov');
    await deviceInfo.thumbnail('v', 10, 10);
    await deviceInfo.fileSizes(['v']);
    await deviceInfo.localFileSizes(['v']);
    await deviceInfo.cancelPlayableVideo('v');

    final byMethod = {for (final call in calls) call.method: call.arguments};
    expect(byMethod['playableVideo'], {'id': 'v', 'allowNetwork': true});
    for (final method in ['thumbnail', 'fileSizes', 'localFileSizes']) {
      final args = byMethod[method];
      expect(args is Map && args['allowNetwork'] == true, isFalse);
    }
    expect(byMethod['cancelPlayableVideo'], 'v');
  });

  test('playableVideoUrl surfaces native errors for the retry state', () async {
    mockMethods((_) => throw PlatformException(code: 'unavailable'));
    expect(deviceInfo.playableVideoUrl('v'), throwsA(isA<PlatformException>()));
  });
}
