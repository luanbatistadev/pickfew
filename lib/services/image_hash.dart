import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const _hashWidth = 9;
const _hashHeight = 8;
const _blockCount = 4;
const _blockBits = 16;
const _blockMask = 0xFFFF;
const _maxBucketSize = 2000;
const _flatHashMaxBits = 2;
const _hashBits = 64;
const _maxAspectRatioDifference = 0.01;
const _gridSize = 16;
const maxCellLuminanceDifference = 6.0;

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
    if (bucket.length > _maxBucketSize) continue;
    for (var i = 0; i < bucket.length; i++) {
      for (var j = i + 1; j < bucket.length; j++) {
        final rootI = find(bucket[i]);
        final rootJ = find(bucket[j]);
        if (rootI == rootJ) continue;
        if (!_isDuplicate(photos[bucket[i]], photos[bucket[j]], maxDistance)) {
          continue;
        }
        parents[rootI] = rootJ;
      }
    }
  }

  final componentsByRoot = <int, List<int>>{};
  for (var index = 0; index < photos.length; index++) {
    if (!eligible[index]) continue;
    componentsByRoot.putIfAbsent(find(index), () => []).add(index);
  }

  final groups = <List<int>>[
    for (final component in componentsByRoot.values)
      if (component.length > 1)
        ...splitIntoCliques(
          component,
          (a, b) => _isDuplicate(photos[a], photos[b], maxDistance),
        ),
  ];
  groups.sort((a, b) => a.first.compareTo(b.first));
  return [
    for (final group in groups) [for (final index in group) photos[index].id],
  ];
}

List<List<T>> splitIntoCliques<T>(
  List<T> items,
  bool Function(T a, T b) matches,
) {
  final cliques = <List<T>>[];
  var remaining = items;
  while (remaining.length > 1) {
    final clique = [remaining.first];
    final others = <T>[];
    for (final item in remaining.skip(1)) {
      if (clique.every((member) => matches(member, item))) {
        clique.add(item);
      } else {
        others.add(item);
      }
    }
    if (clique.length > 1) cliques.add(clique);
    remaining = others;
  }
  return cliques;
}

List<double> luminanceGrid(img.Image image) {
  final small = img.copyResize(
    image,
    width: _gridSize,
    height: _gridSize,
    interpolation: img.Interpolation.average,
  );
  return [
    for (var y = 0; y < _gridSize; y++)
      for (var x = 0; x < _gridSize; x++)
        small.getPixel(x, y).luminance.toDouble(),
  ];
}

bool gridsMatch(List<double> a, List<double> b) {
  for (var i = 0; i < a.length; i++) {
    if ((a[i] - b[i]).abs() > maxCellLuminanceDifference) return false;
  }
  return true;
}

bool looksIdentical(img.Image a, img.Image b) {
  return gridsMatch(luminanceGrid(a), luminanceGrid(b));
}

List<List<String>> verifyGroups(
  ({List<List<String>> groups, Map<String, Uint8List> thumbnails}) input,
) {
  final grids = <String, List<double>>{};
  for (final entry in input.thumbnails.entries) {
    try {
      final image = img.decodeImage(entry.value);
      if (image != null) grids[entry.key] = luminanceGrid(image);
    } catch (_) {}
  }
  return [
    for (final group in input.groups)
      ...splitIntoCliques(
        group.where(grids.containsKey).toList(),
        (a, b) => gridsMatch(grids[a]!, grids[b]!),
      ),
  ];
}

bool _isDuplicate(HashedPhoto a, HashedPhoto b, int maxDistance) {
  return hammingDistance(a.hash, b.hash) <= maxDistance &&
      _similarAspectRatio(a, b);
}

bool _isFlatHash(int hash) {
  final bits = hammingDistance(hash, 0);
  return bits <= _flatHashMaxBits || bits >= _hashBits - _flatHashMaxBits;
}

bool _similarAspectRatio(HashedPhoto a, HashedPhoto b) {
  if (a.height == 0 || b.height == 0) return false;
  final ratioA = a.width / a.height;
  final ratioB = b.width / b.height;
  return (ratioA - ratioB).abs() / max(ratioA, ratioB) <
      _maxAspectRatioDifference;
}
