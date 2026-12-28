import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:swipe/services/image_hash.dart';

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
}
