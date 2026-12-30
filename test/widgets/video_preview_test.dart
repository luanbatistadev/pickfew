import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:pickfew/models/media_item.dart';
import 'package:pickfew/services/device_info_channel.dart';
import 'package:pickfew/widgets/asset_thumbnail.dart';
import 'package:pickfew/widgets/live_photo_preview.dart';
import 'package:pickfew/widgets/video_preview.dart';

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

MediaItem _video(String id) => MediaItem.fromAsset(
  AssetEntity(id: id, typeInt: 2, width: 1920, height: 1080, duration: 10),
);

Widget _host(VideoPreview preview) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 360, height: 600, child: preview)),
);

void main() {
  setUp(ThumbnailMemoryCache.instance.clear);

  testWidgets('requests the poster once at the box size and shows it', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final requests = <String>[];
    Future<Thumbnail?> loader(
      AssetEntity a,
      int w,
      int h,
      Future<void> c,
    ) async {
      requests.add('${a.id}@${w}x$h');
      return (bytes: _png, degraded: true);
    }

    await tester.pumpWidget(
      _host(
        VideoPreview(
          mediaItem: _video('v1'),
          boxSize: const Size(360, 600),
          loader: loader,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(requests, ['v1@720x1200']);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('takes a poster handed in later by the parent', (tester) async {
    final item = _video('v2');
    Widget build(Uint8List? poster) => _host(
      VideoPreview(
        mediaItem: item,
        boxSize: const Size(360, 600),
        thumbnail: poster,
        loader: (a, w, h, c) async => null,
      ),
    );

    await tester.pumpWidget(build(null));
    await tester.pump();
    expect(find.byType(Image), findsNothing);

    await tester.pumpWidget(build(_png));
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
  });

  group('media that is only in iCloud', () {
    const channel = MethodChannel('com.fluttercandies/photo_manager');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<String> calls;

    setUp(() {
      calls = [];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'isLocallyAvailable') return false;
        return null;
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    testWidgets('front video keeps the poster and never loads the file', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          VideoPreview(
            mediaItem: _video('cloud'),
            boxSize: const Size(360, 600),
            thumbnail: _png,
            isFrontCard: true,
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();

      expect(calls, contains('isLocallyAvailable'));
      expect(calls.where((m) => m != 'isLocallyAvailable'), isEmpty);
      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.cloud_outlined), findsOneWidget);
    });

    testWidgets('front live photo keeps the still and never loads the video', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 600,
              child: LivePhotoPreview(
                mediaItem: MediaItem.fromAsset(
                  AssetEntity(id: 'live', typeInt: 1, width: 10, height: 10),
                ),
                thumbnail: _png,
                isFrontCard: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(calls, ['isLocallyAvailable']);
      expect(find.byType(Image), findsOneWidget);
    });
  });
}
