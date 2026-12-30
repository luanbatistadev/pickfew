import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../models/media_item.dart';

const blurThreshold = 100.0;
const blurAnalysisSize = 320;
const _minAnalysisSize = 160;
const _tileGrid = 4;

enum BlurLevel { heavy, medium, light }

class BlurryPhoto {
  final MediaItem item;
  final double blurScore;

  BlurryPhoto({required this.item, required this.blurScore});

  BlurLevel get blurLevel {
    if (blurScore < 20) return BlurLevel.heavy;
    if (blurScore < 50) return BlurLevel.medium;
    return BlurLevel.light;
  }
}

double blurScore(Uint8List imageData) {
  final decoded = img.decodeImage(imageData);
  if (decoded == null) return 999.0;

  final shortest = min(decoded.width, decoded.height);
  if (shortest < _minAnalysisSize) return 999.0;
  final image = shortest > blurAnalysisSize
      ? img.copyResize(
          decoded,
          width: decoded.width * blurAnalysisSize ~/ shortest,
          height: decoded.height * blurAnalysisSize ~/ shortest,
          interpolation: img.Interpolation.average,
        )
      : decoded;

  final grayscale = img.grayscale(image);
  final width = grayscale.width;
  final height = grayscale.height;

  final buffer = grayscale.buffer.asUint8List();
  final nc = grayscale.numChannels;
  final rowStride = width * nc;
  final sums = Float64List(_tileGrid * _tileGrid);
  final squares = Float64List(_tileGrid * _tileGrid);
  final counts = Int32List(_tileGrid * _tileGrid);

  for (var y = 1; y < height - 1; y++) {
    final rowOffset = y * rowStride;
    final topOffset = (y - 1) * rowStride;
    final bottomOffset = (y + 1) * rowStride;
    final tileRow = y * _tileGrid ~/ height * _tileGrid;

    for (var x = 1; x < width - 1; x++) {
      final px = x * nc;
      final laplacian =
          4 * buffer[rowOffset + px] -
          buffer[topOffset + px] -
          buffer[bottomOffset + px] -
          buffer[rowOffset + px - nc] -
          buffer[rowOffset + px + nc];
      final tile = tileRow + x * _tileGrid ~/ width;
      sums[tile] += laplacian;
      squares[tile] += laplacian * laplacian;
      counts[tile]++;
    }
  }

  var sharpest = 0.0;
  for (var tile = 0; tile < counts.length; tile++) {
    if (counts[tile] == 0) continue;
    final mean = sums[tile] / counts[tile];
    final variance = squares[tile] / counts[tile] - mean * mean;
    if (variance > sharpest) sharpest = variance;
  }
  final scale = min(shortest, blurAnalysisSize) / blurAnalysisSize;
  return sharpest * scale * scale;
}
