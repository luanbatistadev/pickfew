import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pickfew/services/image_hash.dart';

img.Image texturedImage() {
  final random = Random(1);
  final image = img.Image(width: 64, height: 64);
  int channel(int base) => (base + random.nextInt(41) - 20).clamp(0, 255);
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 64; x++) {
      final gradient = (x + y) * 2;
      image.setPixelRgb(
        x,
        y,
        channel(gradient),
        channel(255 - gradient),
        channel(gradient ~/ 2 + 60),
      );
    }
  }
  return image;
}

img.Image photo(int seed) {
  final random = Random(seed);
  final image = img.Image(width: 256, height: 256);
  int channel(int base) => (base + random.nextInt(41) - 20).clamp(0, 255);
  for (var y = 0; y < 256; y++) {
    for (var x = 0; x < 256; x++) {
      final gradient = (x + y) ~/ 2;
      image.setPixelRgb(
        x,
        y,
        channel(gradient),
        channel(255 - gradient),
        channel(gradient ~/ 2 + 60),
      );
    }
  }
  for (var i = 0; i < 6; i++) {
    img.fillRect(
      image,
      x1: random.nextInt(200),
      y1: random.nextInt(200),
      x2: random.nextInt(256),
      y2: random.nextInt(256),
      color: img.ColorRgb8(
        random.nextInt(256),
        random.nextInt(256),
        random.nextInt(256),
      ),
    );
  }
  img.fillCircle(
    image,
    x: 128,
    y: 128,
    radius: 40,
    color: img.ColorRgb8(240, 240, 30),
  );
  return image;
}

void drawText(img.Image image, int x1, int y1, int x2, int y2, int seed) {
  final random = Random(seed);
  img.fillRect(
    image,
    x1: x1,
    y1: y1,
    x2: x2 - 1,
    y2: y2 - 1,
    color: img.ColorRgb8(255, 255, 255),
  );
  for (var y = y1 + 2; y + 7 <= y2; y += 10) {
    for (var x = x1 + 2; x + 4 <= x2; x += 6) {
      if (random.nextInt(5) == 0) continue;
      final height = 3 + random.nextInt(5);
      img.fillRect(
        image,
        x1: x,
        y1: y + 7 - height,
        x2: x + 3,
        y2: y + 6,
        color: img.ColorRgb8(20, 20, 20),
      );
    }
  }
}

img.Image receipt({int? patchSize, int patchSeed = 0}) {
  final image = img.Image(width: 256, height: 256);
  drawText(image, 0, 0, 256, 256, 7);
  if (patchSize != null) {
    drawText(image, 100, 120, 100 + patchSize, 120 + patchSize, patchSeed);
  }
  return image;
}

img.Image jpeg(img.Image image, {int quality = 85}) =>
    img.decodeJpg(img.encodeJpg(image, quality: quality))!;

img.Image shifted(img.Image image, int pixels) => img.copyResize(
  img.copyCrop(
    image,
    x: pixels,
    y: pixels,
    width: image.width - pixels,
    height: image.height - pixels,
  ),
  width: image.width,
  height: image.height,
);

Uint8List jpegBytes(img.Image image) =>
    Uint8List.fromList(img.encodeJpg(image, quality: 85));

img.Image circleAt(int x) {
  final image = img.Image(width: 64, height: 64);
  img.fillCircle(
    image,
    x: x,
    y: 30,
    radius: 15,
    color: img.ColorRgb8(200, 80, 20),
  );
  return image;
}

void main() {
  test('mesma imagem reencodada tem distancia ate 2', () {
    final base = texturedImage();
    final copy = img.decodeJpg(img.encodeJpg(base, quality: 85))!;
    expect(
      hammingDistance(differenceHash(base), differenceHash(copy)),
      lessThanOrEqualTo(2),
    );
  });

  test('imagens diferentes tem distancia maior que 10', () {
    expect(
      hammingDistance(
        differenceHash(circleAt(20)),
        differenceHash(circleAt(44)),
      ),
      greaterThan(10),
    );
  });

  test('differenceHashFromBytes decodifica e retorna null para lixo', () {
    final base = circleAt(20);
    expect(differenceHashFromBytes(img.encodePng(base)), differenceHash(base));
    expect(differenceHashFromBytes(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('hammingDistance conta bits', () {
    expect(hammingDistance(0, 0), 0);
    expect(hammingDistance(0, 0xF), 4);
    expect(hammingDistance(-1, 0), 64);
  });

  test('agrupa iguais, separa parecidas e proporcao diferente', () {
    final groups = groupDuplicates([
      HashedPhoto(id: 'a', hash: 0x0F0F, width: 4000, height: 3000),
      HashedPhoto(id: 'b', hash: 0x0F0E, width: 4000, height: 3000),
      HashedPhoto(id: 'c', hash: 0x0F0F ^ 0x3FF, width: 4000, height: 3000),
      HashedPhoto(id: 'd', hash: 0x0F0F, width: 3000, height: 3000),
    ]);
    expect(groups, [
      ['a', 'b'],
    ]);
  });

  test('hashes quase uniformes nao agrupam', () {
    final groups = groupDuplicates([
      HashedPhoto(id: 'a', hash: 0, width: 4000, height: 3000),
      HashedPhoto(id: 'b', hash: 0, width: 4000, height: 3000),
    ]);
    expect(groups, isEmpty);
  });

  test('50 mil hashes agrupam em menos de 3 segundos', () {
    final random = Random(1);
    final photos = List.generate(
      50000,
      (index) => HashedPhoto(
        id: '$index',
        hash: (random.nextInt(1 << 32) << 32) | random.nextInt(1 << 32),
        width: 4000,
        height: 3000,
      ),
    );
    final stopwatch = Stopwatch()..start();
    groupDuplicates(photos);
    expect(stopwatch.elapsedMilliseconds, lessThan(3000));
  });

  test('nao encadeia membros alem da distancia maxima do primeiro', () {
    const base = 0x0F0F0F0F;
    final groups = groupDuplicates([
      HashedPhoto(id: 'a', hash: base, width: 4000, height: 3000),
      HashedPhoto(id: 'b', hash: base ^ 0x3, width: 4000, height: 3000),
      HashedPhoto(id: 'c', hash: base ^ 0xF, width: 4000, height: 3000),
    ]);
    expect(groups, [
      ['a', 'b'],
    ]);
  });

  test(
    '50 mil hashes com um bloco em comum agrupam em menos de 3 segundos',
    () {
      final random = Random(1);
      final photos = List.generate(
        50000,
        (index) => HashedPhoto(
          id: '$index',
          hash:
              (random.nextInt(1 << 32) << 32) |
              (random.nextInt(1 << 16) << 16) |
              0xABCD,
          width: 4000,
          height: 3000,
        ),
      );
      final stopwatch = Stopwatch()..start();
      groupDuplicates(photos);
      expect(stopwatch.elapsedMilliseconds, lessThan(3000));
    },
  );

  test('cada grupo so tem membros a ate 2 bits uns dos outros', () {
    const h = 0x0F0F0F0F;
    final groups = groupDuplicates([
      HashedPhoto(id: 'a', hash: h, width: 4000, height: 3000),
      HashedPhoto(id: 'b', hash: h ^ 0x3, width: 4000, height: 3000),
      HashedPhoto(id: 'c', hash: h ^ 0xC, width: 4000, height: 3000),
    ]);
    expect(groups, [
      ['a', 'b'],
    ]);

    final random = Random(3);
    final photos = <HashedPhoto>[];
    for (var cluster = 0; cluster < 50; cluster++) {
      final base = (random.nextInt(1 << 32) << 32) | random.nextInt(1 << 32);
      for (var member = 0; member < 6; member++) {
        final flips = (1 << random.nextInt(64)) | (1 << random.nextInt(64));
        photos.add(
          HashedPhoto(
            id: '${photos.length}',
            hash: base ^ flips,
            width: 4000,
            height: 3000,
          ),
        );
      }
    }
    final hashById = {for (final photo in photos) photo.id: photo.hash};
    final clustered = groupDuplicates(photos);
    expect(clustered, isNotEmpty);
    for (final group in clustered) {
      for (final a in group) {
        for (final b in group) {
          expect(
            hammingDistance(hashById[a]!, hashById[b]!),
            lessThanOrEqualTo(2),
          );
        }
      }
    }
  });

  test('comparacao de proporcao e simetrica', () {
    List<List<String>> pair(int widthA, int widthB) => groupDuplicates([
      HashedPhoto(id: 'a', hash: 0x0F0F, width: widthA, height: 1000),
      HashedPhoto(id: 'b', hash: 0x0F0F, width: widthB, height: 1000),
    ]);
    expect(pair(1000, 1010), hasLength(1));
    expect(pair(1010, 1000), hasLength(1));
    expect(pair(1000, 1020), isEmpty);
    expect(pair(1020, 1000), isEmpty);
  });

  test('looksIdentical aceita reencode jpeg q85 e q70', () {
    for (final seed in [1, 2, 3]) {
      final base = photo(seed);
      expect(looksIdentical(base, jpeg(base)), isTrue);
      expect(looksIdentical(base, jpeg(base, quality: 70)), isTrue);
    }
    final base = receipt();
    expect(looksIdentical(base, jpeg(base)), isTrue);
    expect(looksIdentical(base, jpeg(base, quality: 70)), isTrue);
  });

  test('looksIdentical rejeita recibo com 1 a 2.5% da area alterada', () {
    final base = receipt();
    for (final size in [26, 32, 40]) {
      for (final seed in [11, 12, 13]) {
        final changed = jpeg(receipt(patchSize: size, patchSeed: seed));
        expect(looksIdentical(base, changed), isFalse, reason: '$size $seed');
      }
    }
  });

  test('looksIdentical rejeita deslocamento de 1%', () {
    for (final seed in [1, 2, 3]) {
      final base = photo(seed);
      expect(looksIdentical(base, shifted(base, 3)), isFalse);
    }
    final base = receipt();
    expect(looksIdentical(base, shifted(base, 3)), isFalse);
  });

  test('verifyGroups tira membro que nao e copia e mantem as copias', () {
    final base = receipt();
    final groups = verifyGroups((
      groups: [
        ['x', 'a', 'b'],
        ['c', 'd'],
        ['e', 'f'],
      ],
      thumbnails: {
        'x': jpegBytes(receipt(patchSize: 32, patchSeed: 12)),
        'a': jpegBytes(base),
        'b': jpegBytes(base),
        'c': jpegBytes(photo(1)),
        'd': jpegBytes(photo(1)),
        'e': jpegBytes(photo(2)),
        'f': Uint8List.fromList([1, 2, 3]),
      },
    ));
    expect(groups, [
      ['a', 'b'],
      ['c', 'd'],
    ]);
  });
}
