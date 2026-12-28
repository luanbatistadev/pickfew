import 'dart:typed_data';

import 'package:image/image.dart' as img;

const _hashWidth = 9;
const _hashHeight = 8;
const _blockCount = 4;
const _blockBits = 16;
const _blockMask = 0xFFFF;
const _flatHashMaxBits = 2;
const _hashBits = 64;
const _maxAspectRatioDifference = 0.01;

class HashedPhoto {
  final String id;
  final int hash;
  final int width;
  final int height;

  const HashedPhoto({
    required this.id,
    required this.hash,
    required this.width,
    required this.height,
  });
}

int differenceHash(img.Image image) {
  final small = img.copyResize(
    image,
    width: _hashWidth,
    height: _hashHeight,
    interpolation: img.Interpolation.average,
  );
  var hash = 0;
  for (var y = 0; y < _hashHeight; y++) {
    for (var x = 0; x < _hashWidth - 1; x++) {
      hash <<= 1;
      if (small.getPixel(x, y).luminance > small.getPixel(x + 1, y).luminance) {
        hash |= 1;
      }
    }
  }
  return hash;
}

int? differenceHashFromBytes(Uint8List encoded) {
  try {
    final image = img.decodeImage(encoded);
    if (image == null) return null;
    return differenceHash(image);
  } catch (_) {
    return null;
  }
}

int hammingDistance(int a, int b) {
  var diff = a ^ b;
  var count = 0;
  while (diff != 0) {
    diff &= diff - 1;
    count++;
  }
  return count;
}

List<List<String>> groupDuplicates(
  List<HashedPhoto> photos, {
  int maxDistance = 2,
}) {
  final parents = List<int>.generate(photos.length, (index) => index);
  final eligible = [for (final photo in photos) !_isFlatHash(photo.hash)];

  int find(int index) {
    var root = index;
    while (parents[root] != root) {
      root = parents[root];
    }
    while (parents[index] != root) {
      final next = parents[index];
      parents[index] = root;
      index = next;
    }
    return root;
  }

  final buckets = <int, List<int>>{};
  for (var index = 0; index < photos.length; index++) {
    if (!eligible[index]) continue;
    for (var block = 0; block < _blockCount; block++) {
      final value = (photos[index].hash >>> (block * _blockBits)) & _blockMask;
      buckets.putIfAbsent((block << _blockBits) | value, () => []).add(index);
    }
  }

  for (final bucket in buckets.values) {
    for (var i = 0; i < bucket.length; i++) {
      for (var j = i + 1; j < bucket.length; j++) {
        final first = photos[bucket[i]];
        final second = photos[bucket[j]];
        if (hammingDistance(first.hash, second.hash) > maxDistance) continue;
        if (!_similarAspectRatio(first, second)) continue;
        parents[find(bucket[i])] = find(bucket[j]);
      }
    }
  }

  final groupsByRoot = <int, List<String>>{};
  for (var index = 0; index < photos.length; index++) {
    groupsByRoot.putIfAbsent(find(index), () => []).add(photos[index].id);
  }
  final firstIndexByRoot = <int, int>{};
  for (var index = 0; index < photos.length; index++) {
    firstIndexByRoot.putIfAbsent(find(index), () => index);
  }
  final roots = groupsByRoot.keys.toList()
    ..sort((a, b) => firstIndexByRoot[a]!.compareTo(firstIndexByRoot[b]!));
  return [
    for (final root in roots)
      if (groupsByRoot[root]!.length > 1) groupsByRoot[root]!,
  ];
}

bool _isFlatHash(int hash) {
  final bits = hammingDistance(hash, 0);
  return bits <= _flatHashMaxBits || bits >= _hashBits - _flatHashMaxBits;
}

bool _similarAspectRatio(HashedPhoto a, HashedPhoto b) {
  if (a.height == 0 || b.height == 0) return false;
  final ratioA = a.width / a.height;
  final ratioB = b.width / b.height;
  return (ratioA - ratioB).abs() / ratioA < _maxAspectRatioDifference;
}
