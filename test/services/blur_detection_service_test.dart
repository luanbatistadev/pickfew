import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';
import 'package:pickfew/l10n/app_localizations.dart';
import 'package:pickfew/models/media_item.dart';
import 'package:pickfew/screens/blurry_photos_screen.dart';
import 'package:pickfew/services/blur_detection_service.dart';

AssetEntity photo(String id) =>
    AssetEntity(id: id, typeInt: 1, width: 100, height: 100);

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

    test('smaller offline renditions keep the same threshold', () {
      for (final shortSide in [288, 240, 192, 160]) {
        img.Image rendition(img.Image image) => img.copyResize(
          image,
          width: shortSide,
          height: shortSide * 4 ~/ 3,
          interpolation: img.Interpolation.average,
        );
        for (final entry in sharp.entries) {
          final reason = '${entry.key} at $shortSide';
          expect(
            _score(rendition(entry.value)),
            greaterThan(blurThreshold * 1.5),
            reason: reason,
          );
          expect(
            _score(rendition(_blurred(entry.value, 0.93))),
            lessThan(blurThreshold / 2),
            reason: reason,
          );
          expect(
            _score(rendition(_blurred(entry.value, 0.6))),
            lessThan(blurThreshold),
            reason: reason,
          );
        }
      }
    });

    test('a rendition too small to judge is not flagged', () {
      final tiny = img.copyResize(
        _blurred(_shapes(0), 0.93),
        width: 90,
        height: 120,
      );
      expect(_score(tiny), greaterThan(blurThreshold));
    });

    test('a large rendition is scored like the analysis size', () {
      final big = img.copyResize(_shapes(0), width: 1512, height: 2016);
      final score = _score(big);
      expect(score, greaterThan(blurThreshold * 4));
      expect(_score(_blurred(big, 0.93)), lessThan(blurThreshold / 2));
    });
  });

  test('blur level follows the score bands and is localized', () async {
    BlurryPhoto photoWith(double score) =>
        BlurryPhoto(item: MediaItem.fromAsset(photo('x')), blurScore: score);
    expect(photoWith(10).blurLevel, BlurLevel.heavy);
    expect(photoWith(30).blurLevel, BlurLevel.medium);
    expect(photoWith(80).blurLevel, BlurLevel.light);

    final pt = await AppLocalizations.delegate.load(const Locale('pt'));
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    final es = await AppLocalizations.delegate.load(const Locale('es'));
    expect(blurLevelLabel(pt, BlurLevel.heavy), 'Muito borrada');
    expect(blurLevelLabel(en, BlurLevel.medium), 'Blurry');
    expect(blurLevelLabel(es, BlurLevel.light), 'Ligeramente borrosa');
  });
}
