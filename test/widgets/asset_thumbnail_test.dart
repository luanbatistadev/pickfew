import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:pickfew/services/device_info_channel.dart';
import 'package:pickfew/services/photo_source.dart';
import 'package:pickfew/theme/app_colors.dart';
import 'package:pickfew/widgets/asset_thumbnail.dart';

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

final _sharpPng = Uint8List.fromList([..._png]);

Thumbnail _degraded(Uint8List bytes) => (bytes: bytes, degraded: true);

Future<Uint8List?> _noSharp(
  AssetEntity asset,
  int widthPx,
  int heightPx,
  Future<void> cancelled,
) async => null;

Widget _host(
  AssetEntity asset,
  ThumbnailLoader loader, {
  double dpr = 3,
  double size = 120,
  SharpThumbnailLoader sharpLoader = _noSharp,
}) {
  return MediaQuery(
    data: MediaQueryData(devicePixelRatio: dpr),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: size,
          height: size,
          child: AssetThumbnail(
            asset: asset,
            loader: loader,
            sharpLoader: sharpLoader,
          ),
        ),
      ),
    ),
  );
}

List<Uint8List> _shownImages(WidgetTester tester) => [
  for (final image in tester.widgetList<Image>(find.byType(Image)))
    (image.image as MemoryImage).bytes,
];

void main() {
  setUp(ThumbnailMemoryCache.instance.clear);

  testWidgets('requests cell size times device pixel ratio', (tester) async {
    final calls = <List<int>>[];
    final asset = AssetEntity(id: 'a1', typeInt: 1, width: 10, height: 10);
    await tester.pumpWidget(
      _host(asset, (a, w, h, c) async {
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
      _host(asset, (a, w, h, c) async {
        calls++;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return _degraded(_png);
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
    await tester.pumpWidget(
      _host(asset, (a, w, h, c) async => _degraded(_png)),
    );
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
    await tester.pumpWidget(_host(asset, (a, w, h, c) async => null));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(Image), findsNothing);
    final box = tester.widget<ColoredBox>(find.byType(ColoredBox).first);
    expect(box.color, AppColors.placeholder);
  });

  testWidgets('second build of the same size hits the cache', (tester) async {
    var calls = 0;
    final asset = AssetEntity(id: 'a5', typeInt: 1, width: 10, height: 10);
    Future<Thumbnail?> loader(
      AssetEntity a,
      int w,
      int h,
      Future<void> c,
    ) async {
      calls++;
      return _degraded(_png);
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
      _host(asset, (a, w, h, c) async => throw StateError('x')),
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
      loader: (a, w, h, c) async =>
          a.id == 'b1' ? throw StateError('x') : _degraded(_png),
    );
    expect(ThumbnailMemoryCache.instance.get('b2@20x20'), isNotNull);
    expect(ThumbnailMemoryCache.instance.get('b1@20x20'), isNull);
  });

  testWidgets('widget and prefetch share one in-flight load', (tester) async {
    var calls = 0;
    final asset = AssetEntity(id: 'c1', typeInt: 1, width: 10, height: 10);
    Future<Thumbnail?> loader(
      AssetEntity a,
      int w,
      int h,
      Future<void> c,
    ) async {
      calls++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return _degraded(_png);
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
    Future<Thumbnail?> loader(AssetEntity a, int w, int h, Future<void> c) {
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
      if (call.method != 'thumbnail') return Future.value();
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
    await tester.pump(const Duration(seconds: 9));
    expect(finished, isFalse);
    await tester.pump(const Duration(seconds: 2));
    expect(finished, isTrue);
    expect(result, isNull);

    cache.load(asset, 10, 10, localThumbnailLoader);
    await tester.pump();
    expect(calls, 2);
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets(
    'a 200 pt tile at dpr 3 asks the sharp stage for at least 600 px',
    (tester) async {
      final sizes = <List<int>>[];
      final asset = AssetEntity(id: 's1', typeInt: 1, width: 10, height: 10);
      await tester.pumpWidget(
        _host(
          asset,
          (a, w, h, c) async => _degraded(_png),
          size: 200,
          sharpLoader: (a, w, h, cancelled) async {
            sizes.add([w, h]);
            return null;
          },
        ),
      );
      await tester.pump();
      await tester.pump();
      debugPrint('sharp request for 200 pt at dpr 3: ${sizes.single}');
      expect(sizes.single[0], greaterThanOrEqualTo(600));
      expect(sizes.single[1], greaterThanOrEqualTo(600));
    },
  );

  test('sharp request size rounds up to the next 256 and keeps the aspect', () {
    expect(sharpRequestSize(600, 600), (width: 768, height: 768));
    expect(sharpRequestSize(1230, 1230), (width: 1280, height: 1280));
    expect(sharpRequestSize(600, 810), (width: 759, height: 1024));
    expect(sharpRequestSize(200, 100), (width: 256, height: 128));
    expect(sharpRequestSize(3000, 1500), (width: 3072, height: 1536));
    expect(sharpRequestSize(512, 300), (width: 512, height: 300));
  });

  testWidgets('the sharp image replaces the local one and later loads get it', (
    tester,
  ) async {
    final asset = AssetEntity(id: 's2', typeInt: 1, width: 10, height: 10);
    var sharpCalls = 0;
    Future<Uint8List?> sharp(
      AssetEntity a,
      int w,
      int h,
      Future<void> c,
    ) async {
      sharpCalls++;
      return _sharpPng;
    }

    await tester.pumpWidget(
      _host(asset, (a, w, h, c) async => _degraded(_png), sharpLoader: sharp),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(_shownImages(tester).last, same(_sharpPng));
    final opacities = tester
        .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
        .map((o) => o.opacity);
    expect(opacities.last, 1);

    final cache = ThumbnailMemoryCache.instance;
    expect(cache.get(ThumbnailMemoryCache.keyFor('s2', 360, 360)), isNull);
    expect(
      cache.get(ThumbnailMemoryCache.keyFor('s2', 360, 360, sharp: true)),
      same(_sharpPng),
    );
    expect(
      await cache.load(asset, 360, 360, (a, w, h, c) async => _degraded(_png)),
      same(_sharpPng),
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _host(asset, (a, w, h, c) async => _degraded(_png), sharpLoader: sharp),
    );
    await tester.pump();
    expect(_shownImages(tester), [same(_sharpPng)]);
    expect(sharpCalls, 1);
  });

  testWidgets('disposing the tile cancels the sharp request', (tester) async {
    final asset = AssetEntity(id: 's3', typeInt: 1, width: 10, height: 10);
    final pending = Completer<Uint8List?>();
    Future<void>? cancelled;
    var wasCancelled = false;

    await tester.pumpWidget(
      _host(
        asset,
        (a, w, h, c) async => _degraded(_png),
        sharpLoader: (a, w, h, c) {
          cancelled = c..then((_) => wasCancelled = true);
          return pending.future;
        },
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(cancelled, isNotNull);
    expect(wasCancelled, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(wasCancelled, isTrue);

    pending.complete(_sharpPng);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed sharp stage keeps the local image silently', (
    tester,
  ) async {
    final asset = AssetEntity(id: 's4', typeInt: 1, width: 10, height: 10);
    await tester.pumpWidget(
      _host(
        asset,
        (a, w, h, c) async => _degraded(_png),
        sharpLoader: (a, w, h, c) async => throw StateError('offline'),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect(_shownImages(tester), [same(_png)]);
    expect(
      ThumbnailMemoryCache.instance.get(
        ThumbnailMemoryCache.keyFor('s4', 360, 360),
      ),
      same(_png),
    );
  });

  testWidgets('the sharp stage still runs when there is no local rendition', (
    tester,
  ) async {
    final asset = AssetEntity(id: 's5', typeInt: 1, width: 10, height: 10);
    await tester.pumpWidget(
      _host(
        asset,
        (a, w, h, c) async => null,
        sharpLoader: (a, w, h, c) async => _sharpPng,
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(_shownImages(tester), [same(_sharpPng)]);
  });

  testWidgets('a final local thumbnail skips the sharp stage', (tester) async {
    final asset = AssetEntity(id: 'f1', typeInt: 1, width: 10, height: 10);
    var sharpCalls = 0;
    await tester.pumpWidget(
      _host(
        asset,
        (a, w, h, c) async => (bytes: _png, degraded: false),
        sharpLoader: (a, w, h, c) async {
          sharpCalls++;
          return _sharpPng;
        },
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(sharpCalls, 0);
    expect(_shownImages(tester), [same(_png)]);
    final cache = ThumbnailMemoryCache.instance;
    expect(
      cache.get(ThumbnailMemoryCache.keyFor('f1', 360, 360, sharp: true)),
      same(_png),
    );
    expect(cache.get(ThumbnailMemoryCache.keyFor('f1', 360, 360)), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _host(
        asset,
        (a, w, h, c) async => fail('cached'),
        sharpLoader: (a, w, h, c) async => fail('cached'),
      ),
    );
    await tester.pump();
    expect(_shownImages(tester), [same(_png)]);
  });

  testWidgets('a disposed tile cancels its local request once nobody else '
      'waits for it', (tester) async {
    final asset = AssetEntity(id: 'o1', typeInt: 1, width: 10, height: 10);
    final pending = Completer<Thumbnail?>();
    var cancelled = false;
    var calls = 0;
    Future<Thumbnail?> loader(AssetEntity a, int w, int h, Future<void> c) {
      calls++;
      c.then((_) => cancelled = true);
      return pending.future;
    }

    Widget two({required bool second}) => Row(
      textDirection: TextDirection.ltr,
      children: [
        Expanded(child: _host(asset, loader, size: 40)),
        if (second) Expanded(child: _host(asset, loader, size: 40)),
      ],
    );

    await tester.pumpWidget(two(second: true));
    await tester.pump();
    expect(calls, 1);

    await tester.pumpWidget(two(second: false));
    await tester.pump();
    expect(cancelled, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(cancelled, isTrue);

    pending.complete(null);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
