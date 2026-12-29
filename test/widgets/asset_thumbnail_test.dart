import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:swipe/services/photo_source.dart';
import 'package:swipe/theme/app_colors.dart';
import 'package:swipe/widgets/asset_thumbnail.dart';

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

Widget _host(AssetEntity asset, ThumbnailLoader loader, {double dpr = 3}) {
  return MediaQuery(
    data: MediaQueryData(devicePixelRatio: dpr),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 120,
          height: 120,
          child: AssetThumbnail(asset: asset, loader: loader),
        ),
      ),
    ),
  );
}

void main() {
  setUp(ThumbnailMemoryCache.instance.clear);

  testWidgets('requests cell size times device pixel ratio', (tester) async {
    final calls = <List<int>>[];
    final asset = AssetEntity(id: 'a1', typeInt: 1, width: 10, height: 10);
    await tester.pumpWidget(
      _host(asset, (a, w, h) async {
        calls.add([w, h]);
        return null;
      }),
    );
    await tester.pump();
    expect(calls, [
      [360, 360],
    ]);
  });

  testWidgets('shows the grey placeholder while loading', (tester) async {
    var calls = 0;
    final asset = AssetEntity(id: 'a2', typeInt: 1, width: 10, height: 10);
    await tester.pumpWidget(
      _host(asset, (a, w, h) async {
        calls++;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return _png;
      }),
    );
    final box = tester.widget<ColoredBox>(find.byType(ColoredBox).first);
    expect(box.color, AppColors.placeholder);
    await tester.pump();
    await tester.pump();
    expect(calls, 1);
    await tester.pump(const Duration(milliseconds: 60));
  });

  testWidgets('fades the image in', (tester) async {
    final asset = AssetEntity(id: 'a3', typeInt: 1, width: 10, height: 10);
    await tester.pumpWidget(_host(asset, (a, w, h) async => _png));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final opacity = tester.widget<AnimatedOpacity>(
      find.byType(AnimatedOpacity),
    );
    expect(opacity.opacity, 1);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('keeps the placeholder when the loader returns null', (
    tester,
  ) async {
    final asset = AssetEntity(id: 'a4', typeInt: 1, width: 10, height: 10);
    await tester.pumpWidget(_host(asset, (a, w, h) async => null));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(Image), findsNothing);
    final box = tester.widget<ColoredBox>(find.byType(ColoredBox).first);
    expect(box.color, AppColors.placeholder);
  });

  testWidgets('second build of the same size hits the cache', (tester) async {
    var calls = 0;
    final asset = AssetEntity(id: 'a5', typeInt: 1, width: 10, height: 10);
    Future<Uint8List?> loader(AssetEntity a, int w, int h) async {
      calls++;
      return _png;
    }

    await tester.pumpWidget(_host(asset, loader));
    await tester.pump();
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_host(asset, loader));
    await tester.pump();
    expect(calls, 1);
  });

  testWidgets('a throwing loader keeps the placeholder', (tester) async {
    final asset = AssetEntity(id: 'a6', typeInt: 1, width: 10, height: 10);
    await tester.pumpWidget(
      _host(asset, (a, w, h) async => throw StateError('x')),
    );
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsNothing);
  });

  test('byte budget evicts least recently used and skips oversized data', () {
    final cache = ThumbnailMemoryCache.withBudget(100);
    cache.put('a', Uint8List(40));
    cache.put('b', Uint8List(40));
    expect(cache.get('a'), isNotNull);
    cache.put('c', Uint8List(40));
    expect(cache.get('b'), isNull);
    expect(cache.get('a'), isNotNull);
    expect(cache.get('c'), isNotNull);
    cache.put('huge', Uint8List(101));
    expect(cache.get('huge'), isNull);
    expect(cache.get('a'), isNotNull);
    cache.put('a', Uint8List(10));
    cache.put('d', Uint8List(80));
    expect(cache.get('c'), isNull);
    expect(cache.get('a'), isNotNull);
  });

  test('prefetch continues past a throwing asset', () async {
    final bad = AssetEntity(id: 'b1', typeInt: 1, width: 10, height: 10);
    final good = AssetEntity(id: 'b2', typeInt: 1, width: 10, height: 10);
    await prefetchThumbnails(
      [bad, good],
      const Size(10, 10),
      2,
      loader: (a, w, h) async => a.id == 'b1' ? throw StateError('x') : _png,
    );
    expect(ThumbnailMemoryCache.instance.get('b2@20x20'), isNotNull);
    expect(ThumbnailMemoryCache.instance.get('b1@20x20'), isNull);
  });

  testWidgets('widget and prefetch share one in-flight load', (tester) async {
    var calls = 0;
    final asset = AssetEntity(id: 'c1', typeInt: 1, width: 10, height: 10);
    Future<Uint8List?> loader(AssetEntity a, int w, int h) async {
      calls++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return _png;
    }

    final prefetch = prefetchThumbnails(
      [asset],
      const Size(120, 120),
      3,
      loader: loader,
    );
    await tester.pumpWidget(_host(asset, loader));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    await prefetch;
    await tester.pump();
    expect(calls, 1);
  });

  test('a synchronously throwing loader is retried on the next load', () async {
    var calls = 0;
    final asset = AssetEntity(id: 'd1', typeInt: 1, width: 10, height: 10);
    Future<Uint8List?> loader(AssetEntity a, int w, int h) {
      calls++;
      throw StateError('x');
    }

    final cache = ThumbnailMemoryCache.instance;
    expect(await cache.load(asset, 10, 10, loader), isNull);
    expect(await cache.load(asset, 10, 10, loader), isNull);
    expect(calls, 2);
  });

  testWidgets('a native thumbnail that never answers gives up and can retry', (
    tester,
  ) async {
    const channel = MethodChannel('pickfew/device');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) {
      calls++;
      return Completer<Object?>().future;
    });
    useNativeThumbnails = true;
    addTearDown(() {
      useNativeThumbnails = false;
      messenger.setMockMethodCallHandler(channel, null);
    });
    final cache = ThumbnailMemoryCache.withBudget(1024);
    final asset = AssetEntity(id: 'stuck', typeInt: 1, width: 1, height: 1);

    Uint8List? result = Uint8List(1);
    var finished = false;
    cache.load(asset, 10, 10, localThumbnailLoader).then((data) {
      result = data;
      finished = true;
    });
    await tester.pump(const Duration(seconds: 7));
    expect(finished, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(finished, isTrue);
    expect(result, isNull);

    cache.load(asset, 10, 10, localThumbnailLoader);
    await tester.pump();
    expect(calls, 2);
    await tester.pump(const Duration(seconds: 9));
  });
}
