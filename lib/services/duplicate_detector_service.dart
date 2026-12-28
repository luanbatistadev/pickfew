
import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/media_item.dart';
import 'image_hash.dart';
import 'kept_media_service.dart';
import 'photo_hash_cache.dart';
import 'photo_source.dart';

const _batchSize = 100;
const _batchPause = Duration(milliseconds: 30);

class DuplicateGroup {
  final List<MediaItem> items;
  final int totalSize;

  const DuplicateGroup({required this.items, required this.totalSize});

  int get potentialSavings => totalSize - (totalSize ~/ items.length);
}

class DuplicateScanProgress {
  final int current;
  final int total;
  final ScanPhase phase;
  final DuplicateGroup? newGroup;
  final bool isComplete;
  final String? error;

  const DuplicateScanProgress({
    required this.current,
    required this.total,
    this.phase = ScanPhase.loading,
    this.newGroup,
    this.isComplete = false,
    this.error,
  });
}

enum ScanPhase { loading, grouping, hashing }

List<int?> _hashThumbnails(List<Uint8List> thumbnails) {
  return [for (final bytes in thumbnails) differenceHashFromBytes(bytes)];
}

MediaItem chooseKeeper(List<MediaItem> items, {Map<String, int> sizes = const {}}) {
  var best = items.first;
  for (final item in items.skip(1)) {
    if (_isBetterKeeper(item, best, sizes)) best = item;
  }
  return best;
}

bool _isBetterKeeper(MediaItem a, MediaItem b, Map<String, int> sizes) {
  if (a.asset.isFavorite != b.asset.isFavorite) return a.asset.isFavorite;
  final pixelsA = a.asset.width * a.asset.height;
  final pixelsB = b.asset.width * b.asset.height;
  if (pixelsA != pixelsB) return pixelsA > pixelsB;
  return (sizes[a.asset.id] ?? 0) > (sizes[b.asset.id] ?? 0);
}

class DuplicateDetectorService {
  final KeptMediaService _keptService = KeptMediaService();
  final PhotoSource _source;
  final PhotoHashCache _cache;
  final bool _ownsCache;

  DuplicateDetectorService({PhotoSource? source, PhotoHashCache? cache})
      : _source = source ?? DevicePhotoSource(),
        _cache = cache ?? PhotoHashCache(),
        _ownsCache = cache == null;

  Stream<DuplicateScanProgress> detectDuplicatesStream() async* {
    try {
      yield const DuplicateScanProgress(current: 0, total: 0, phase: ScanPhase.loading);

      if (_ownsCache) await _cache.init();

      final total = await _source.count();
      final hashed = <HashedPhoto>[];
      final assetsById = <String, AssetEntity>{};
      var processed = 0;

      for (var start = 0; start < total; start += _batchSize) {
        final end = (start + _batchSize).clamp(0, total);
        final batch = (await _source.range(start, end))
            .where((asset) => !_keptService.isKept(asset.id))
            .toList();

        yield DuplicateScanProgress(current: processed, total: total, phase: ScanPhase.loading);

        final hashes = <String, int>{};
        final missing = <AssetEntity>[];
        for (final asset in batch) {
          final cached = _cache.hashFor(asset.id, _modifiedMillis(asset));
          if (cached == null) {
            missing.add(asset);
          } else {
            hashes[asset.id] = cached;
          }
        }

        if (missing.isNotEmpty) {
          yield DuplicateScanProgress(current: processed, total: total, phase: ScanPhase.hashing);
          hashes.addAll(await _hashMissing(missing));
        }

        for (final asset in batch) {
          final hash = hashes[asset.id];
          if (hash == null) continue;
          assetsById[asset.id] = asset;
          hashed.add(HashedPhoto(id: asset.id, hash: hash, width: asset.width, height: asset.height));
        }

        processed += end - start;
        yield DuplicateScanProgress(current: processed, total: total, phase: ScanPhase.hashing);
        await Future.delayed(_batchPause);
      }

      final groups = groupDuplicates(hashed);

      for (var i = 0; i < groups.length; i++) {
        final items = groups[i].map((id) => MediaItem.fromAsset(assetsById[id]!)).toList();
        yield DuplicateScanProgress(
          current: i,
          total: groups.length,
          phase: ScanPhase.grouping,
          newGroup: await _buildGroup(items),
        );
      }

      yield DuplicateScanProgress(
        current: groups.length,
        total: groups.length,
        phase: ScanPhase.grouping,
        isComplete: true,
      );
    } catch (e) {
      yield DuplicateScanProgress(current: 0, total: 0, isComplete: true, error: e.toString());
    }
  }

  int _modifiedMillis(AssetEntity asset) => asset.modifiedDateTime.millisecondsSinceEpoch;

  Future<Map<String, int>> _hashMissing(List<AssetEntity> missing) async {
    final thumbnailed = <AssetEntity>[];
    final thumbnails = <Uint8List>[];
    for (final asset in missing) {
      final bytes = await _source.localThumbnail(asset);
      if (bytes == null) continue;
      thumbnailed.add(asset);
      thumbnails.add(bytes);
    }

    final computed = await compute(_hashThumbnails, thumbnails);

    final fresh = <String, ({int modified, int hash})>{};
    for (var i = 0; i < thumbnailed.length; i++) {
      final hash = computed[i];
      if (hash == null) continue;
      fresh[thumbnailed[i].id] = (modified: _modifiedMillis(thumbnailed[i]), hash: hash);
    }
    await _cache.saveAll(fresh);
    return {for (final entry in fresh.entries) entry.key: entry.value.hash};
  }

  Future<DuplicateGroup> _buildGroup(List<MediaItem> items) async {
    final sizes = <String, int>{};
    for (final item in items) {
      sizes[item.asset.id] = await _source.localFileSize(item.asset);
    }
    final keeper = chooseKeeper(items, sizes: sizes);
    final ordered = [keeper, ...items.where((item) => item != keeper)];
    return DuplicateGroup(
      items: ordered,
      totalSize: sizes.values.fold(0, (sum, size) => sum + size),
    );
  }
}
