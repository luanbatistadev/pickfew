import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';

import '../models/media_item.dart';
import 'kept_media_service.dart';
import 'photo_source.dart';

const blurThreshold = 100.0;
const _analysisSize = 384;
const _tileGrid = 4;
const _concurrency = 4;

class BlurryPhoto {
  final MediaItem item;
  final double blurScore;

  BlurryPhoto({required this.item, required this.blurScore});

  String get blurLabel {
    if (blurScore < 20) return 'Muito borrada';
    if (blurScore < 50) return 'Borrada';
    return 'Levemente borrada';
  }
}

class BlurryScanProgress {
  final int current;
  final int total;
  final List<BlurryPhoto> blurryPhotos;
  final bool isComplete;
  final String? error;

  const BlurryScanProgress({
    required this.current,
    required this.total,
    required this.blurryPhotos,
    this.isComplete = false,
    this.error,
  });
}

class BlurDetectionService {
  final KeptMediaService _keptService = KeptMediaService();
  final PhotoSource _source;

  BlurDetectionService({PhotoSource? source})
    : _source = source ?? DevicePhotoSource();

  Stream<BlurryScanProgress> detectBlurryPhotosStream() async* {
    final blurryPhotos = <BlurryPhoto>[];

    try {
      yield BlurryScanProgress(current: 0, total: 0, blurryPhotos: blurryPhotos);

      final scanCount = await _source.count();

      if (scanCount == 0) {
        yield BlurryScanProgress(current: 0, total: 0, blurryPhotos: blurryPhotos, isComplete: true);
        return;
      }

      yield BlurryScanProgress(current: 0, total: scanCount, blurryPhotos: blurryPhotos);

      int processed = 0;
      const batchSize = 20;

      for (var start = 0; start < scanCount; start += batchSize) {
        final end = (start + batchSize).clamp(0, scanCount);
        final assets = await _source.range(start, end);

        final candidates = <AssetEntity>[];
        for (final asset in assets) {
          if (asset.isFavorite || _keptService.isKept(asset.id)) continue;
          if (asset.type != AssetType.image) continue;
          candidates.add(asset);
        }

        for (var i = 0; i < candidates.length; i += _concurrency) {
          final chunk = candidates.skip(i).take(_concurrency).toList();
          final futures = chunk.map((asset) => _calculateBlurScore(asset));
          final results = await Future.wait(futures);

          for (var j = 0; j < chunk.length; j++) {
            final score = results[j];
            if (score != null && score < blurThreshold) {
              blurryPhotos.add(BlurryPhoto(
                item: MediaItem.fromAsset(chunk[j]),
                blurScore: score,
              ));
            }
          }
        }

        processed += assets.length;

        yield BlurryScanProgress(
          current: processed.clamp(0, scanCount),
          total: scanCount,
          blurryPhotos: List.from(blurryPhotos),
        );
      }

      blurryPhotos.sort((a, b) => a.blurScore.compareTo(b.blurScore));

      yield BlurryScanProgress(
        current: scanCount,
        total: scanCount,
        blurryPhotos: blurryPhotos,
        isComplete: true,
      );
    } catch (e) {
      debugPrint('Blur scan error: $e');
      yield BlurryScanProgress(
        current: 0,
        total: 0,
        blurryPhotos: blurryPhotos,
        isComplete: true,
        error: e.toString(),
      );
    }
  }

  Future<double?> _calculateBlurScore(AssetEntity asset) async {
    try {
      final thumbData = await localThumbnailData(
        asset,
        const ThumbnailSize(_analysisSize, _analysisSize),
        allowDegraded: false,
      );

      if (thumbData == null) return null;

      return await compute(blurScore, thumbData);
    } catch (e) {
      debugPrint('Failed to calculate blur score for ${asset.id}: $e');
      return null;
    }
  }
}

double blurScore(Uint8List imageData) {
  final decoded = img.decodeImage(imageData);
  if (decoded == null) return 999.0;

  final longest = decoded.width > decoded.height
      ? decoded.width
      : decoded.height;
  final image = longest > _analysisSize
      ? img.copyResize(
          decoded,
          width: decoded.width * _analysisSize ~/ longest,
          height: decoded.height * _analysisSize ~/ longest,
          interpolation: img.Interpolation.average,
        )
      : decoded;

  final grayscale = img.grayscale(image);
  final width = grayscale.width;
  final height = grayscale.height;

  if (width < 3 || height < 3) return 999.0;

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
  return sharpest;
}
