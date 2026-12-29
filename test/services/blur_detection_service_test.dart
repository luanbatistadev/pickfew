import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';
import 'package:swipe/models/media_item.dart';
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

const _width = 756;
const _height = 1008;

img.Image _shapes(int seed) {
  final random = Random(seed);
  final image = img.Image(width: _width, height: _height);
  img.fill(image, color: img.ColorRgb8(60 + random.nextInt(60), 160, 50));
  for (var i = 0; i < 120; i++) {
    img.drawLine(
      image,
      x1: random.nextInt(_width),
      y1: random.nextInt(_height),
      x2: random.nextInt(_width),
      y2: random.nextInt(_height),
      color: img.ColorRgb8(255, 255, 255),
    );
  }
  for (var i = 0; i < 25; i++) {
    final color = img.ColorRgb8(
      random.nextInt(256),
      random.nextInt(256),
      random.nextInt(256),
    );
    final x = random.nextInt(_width);
    final y = random.nextInt(_height);
    final size = 30 + random.nextInt(90);
    if (i.isEven) {
      img.fillCircle(image, x: x, y: y, radius: size ~/ 2, color: color);
    } else {
      img.fillRect(
        image,
        x1: x,
        y1: y,
        x2: x + size,
        y2: y + size,
        color: color,
      );
    }
  }
  return image;
}

img.Image _skyline() {
  final random = Random(1);
  final image = img.Image(width: _width, height: _height);
  for (var y = 0; y < _height; y++) {
    for (var x = 0; x < _width; x++) {
      image.setPixelRgb(
        x,
        y,
        120 + y * 60 ~/ _height,
        170 + y * 40 ~/ _height,
        230,
      );
    }
  }
  final ground = _height * 3 ~/ 4;
  img.fillRect(
    image,
    x1: 0,
    y1: ground,
    x2: _width,
    y2: _height,
    color: img.ColorRgb8(90, 90, 95),
  );
  for (var i = 0; i < 12; i++) {
    final x = random.nextInt(_width - 60);
    img.fillRect(
      image,
      x1: x,
      y1: ground - 40 - random.nextInt(120),
      x2: x + 20 + random.nextInt(40),
      y2: ground,
      color: img.ColorRgb8(
        random.nextInt(80),
        random.nextInt(80),
        random.nextInt(80),
      ),
    );
  }
  for (var y = ground; y < _height; y += 8) {
    img.drawLine(
      image,
      x1: 0,
      y1: y,
      x2: _width,
      y2: y,
      color: img.ColorRgb8(200, 200, 200),
    );
  }
  return image;
}

img.Image _wallWithFrame() {
  final image = img.Image(width: _width, height: _height);
  img.fill(image, color: img.ColorRgb8(225, 220, 210));
  img.fillRect(
    image,
    x1: 300,
    y1: 380,
    x2: 460,
    y2: 600,
    color: img.ColorRgb8(40, 30, 20),
  );
  img.drawRect(
    image,
    x1: 290,
    y1: 370,
    x2: 470,
    y2: 610,
    color: img.ColorRgb8(250, 250, 250),
    thickness: 4,
  );
  return image;
}

img.Image _blurred(img.Image image, double sigmaPercentOfWidth) =>
    img.gaussianBlur(
      image.clone(),
      radius: (image.width * sigmaPercentOfWidth / 100 * 1.5).round(),
    );

double _score(img.Image image) =>
    blurScore(Uint8List.fromList(img.encodeJpg(image, quality: 80)));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('blurScore calibration', () {
    final sharp = {
      for (var seed = 0; seed < 3; seed++) 'shapes $seed': _shapes(seed),
      'skyline': _skyline(),
      'wall with frame': _wallWithFrame(),
    };

    test('sharp photos, even mostly flat ones, are not blurry', () {
      for (final entry in sharp.entries) {
        expect(
          _score(entry.value),
          greaterThan(blurThreshold * 4),
          reason: entry.key,
        );
      }
    });

    test('seed strength blur and half of it are blurry', () {
      for (final entry in sharp.entries) {
        expect(
          _score(_blurred(entry.value, 0.93)),
          lessThan(blurThreshold / 2),
          reason: entry.key,
        );
        expect(
          _score(_blurred(entry.value, 0.6)),
          lessThan(blurThreshold / 2),
          reason: entry.key,
        );
      }
    });

    test('mild blur stays above the threshold', () {
      for (var seed = 0; seed < 3; seed++) {
        expect(
          _score(_blurred(_shapes(seed), 0.3)),
          greaterThan(blurThreshold),
          reason: 'shapes $seed',
        );
      }
    });

    test('a sharp subject on a blurred background is not blurry', () {
      final image = _blurred(_shapes(0), 0.93);
      img.compositeImage(
        image,
        img.copyCrop(_shapes(1), x: 0, y: 0, width: 200, height: 260),
        dstX: 280,
        dstY: 370,
      );
      expect(_score(image), greaterThan(blurThreshold));
    });

    test('a large rendition is scored like the analysis size', () {
      final big = img.copyResize(_shapes(0), width: 1512, height: 2016);
      final score = _score(big);
      expect(score, greaterThan(blurThreshold * 4));
      expect(_score(_blurred(big, 0.93)), lessThan(blurThreshold / 2));
    });
  });

  test('blur label follows the score bands', () {
    BlurryPhoto photoWith(double score) =>
        BlurryPhoto(item: MediaItem.fromAsset(photo('x')), blurScore: score);
    expect(photoWith(10).blurLabel, 'Muito borrada');
    expect(photoWith(30).blurLabel, 'Borrada');
    expect(photoWith(80).blurLabel, 'Levemente borrada');
  });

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
