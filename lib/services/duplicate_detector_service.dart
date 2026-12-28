import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/media_item.dart';
import 'image_hash.dart';
import 'kept_media_service.dart';
import 'photo_hash_cache.dart';
import 'photo_source.dart';

const _batchSize = 100;
const _batchPause = Duration(milliseconds: 30);
const _thumbnailConcurrency = 8;
const _verificationChunkSize = 200;

class DuplicateGroup {
  final List<MediaItem> items;
  final int totalSize;

  const DuplicateGroup({required this.items, this.totalSize = 0});

  Iterable<String> get suggestedDeletions => [
    for (final item in items.skip(1))
      if (!item.asset.isFavorite) item.asset.id,
  ];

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

MediaItem chooseKeeper(List<MediaItem> items) {
  var best = items.first;
  for (final item in items.skip(1)) {
    if (_isBetterKeeper(item, best)) best = item;
  }
  return best;
}

bool _isBetterKeeper(MediaItem a, MediaItem b) {
  if (a.asset.isFavorite != b.asset.isFavorite) return a.asset.isFavorite;
  return a.asset.width * a.asset.height > b.asset.width * b.asset.height;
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
      yield const DuplicateScanProgress(
        current: 0,
        total: 0,
        phase: ScanPhase.loading,
      );

      if (_ownsCache) await _cache.init();

      final total = await _source.count();
      final hashed = <HashedPhoto>[];
      final assetsById = <String, AssetEntity>{};
      var processed = 0;

      for (var start = 0; start < total; start += _batchSize) {
        final end = (start + _batchSize).clamp(0, total);
        final batch = (await _source.range(
          start,
          end,
        )).where((asset) => !_keptService.isKept(asset.id)).toList();

        yield DuplicateScanProgress(
          current: processed,
          total: total,
          phase: ScanPhase.loading,
        );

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
          yield DuplicateScanProgress(
            current: processed,
            total: total,
            phase: ScanPhase.hashing,
          );
          hashes.addAll(await _hashMissing(missing));
        }

        for (final asset in batch) {
          final hash = hashes[asset.id];
          if (hash == null) continue;
          assetsById[asset.id] = asset;
          hashed.add(
            HashedPhoto(
              id: asset.id,
              hash: hash,
              width: asset.width,
              height: asset.height,
            ),
          );
        }

        processed += end - start;
        yield DuplicateScanProgress(
          current: processed,
          total: total,
          phase: ScanPhase.hashing,
        );
        await Future.delayed(_batchPause);
      }

      final candidates = await compute(groupDuplicates, hashed);
      var verified = 0;

      for (var start = 0; start < candidates.length;) {
        final chunk = <List<String>>[];
        var members = 0;
        while (start < candidates.length && members < _verificationChunkSize) {
          chunk.add(candidates[start]);
          members += candidates[start].length;
          start++;
        }

        final assets = [
          for (final group in chunk)
            for (final id in group) assetsById[id]!,
        ];
        final thumbnails = await _fetchThumbnails(
          assets,
          _source.verificationThumbnail,
        );
        final groups = await compute(verifyGroups, (
          groups: chunk,
          thumbnails: thumbnails,
        ));

        for (final group in groups) {
          verified++;
          yield DuplicateScanProgress(
            current: start,
            total: candidates.length,
            phase: ScanPhase.grouping,
            newGroup: _buildGroup([
              for (final id in group) MediaItem.fromAsset(assetsById[id]!),
            ]),
          );
        }
        yield DuplicateScanProgress(
          current: start,
          total: candidates.length,
          phase: ScanPhase.grouping,
        );
      }

      yield DuplicateScanProgress(
        current: verified,
        total: verified,
        phase: ScanPhase.grouping,
        isComplete: true,
      );
    } catch (e) {
      yield DuplicateScanProgress(
        current: 0,
        total: 0,
        isComplete: true,
        error: e.toString(),
      );
    }
  }

  int _modifiedMillis(AssetEntity asset) =>
      asset.modifiedDateTime.millisecondsSinceEpoch;

  Future<Map<String, Uint8List>> _fetchThumbnails(
    List<AssetEntity> assets,
    Future<Uint8List?> Function(AssetEntity) fetch,
  ) async {
    final thumbnails = <String, Uint8List>{};
    for (var start = 0; start < assets.length; start += _thumbnailConcurrency) {
      final chunk = assets.skip(start).take(_thumbnailConcurrency).toList();
      final results = await Future.wait(
        chunk.map((asset) => _fetchSafely(asset, fetch)),
      );
      for (var i = 0; i < chunk.length; i++) {
        final bytes = results[i];
        if (bytes != null) thumbnails[chunk[i].id] = bytes;
      }
    }
    return thumbnails;
  }

  Future<Uint8List?> _fetchSafely(
    AssetEntity asset,
    Future<Uint8List?> Function(AssetEntity) fetch,
  ) async {
    try {
      return await fetch(asset);
    } catch (e) {
      debugPrint('Skipping asset ${asset.id}: $e');
      return null;
    }
  }

  Future<Map<String, int>> _hashMissing(List<AssetEntity> missing) async {
    final thumbnails = await _fetchThumbnails(missing, _source.localThumbnail);
    if (thumbnails.isEmpty) return {};

    final ids = thumbnails.keys.toList();
    final computed = await compute(_hashThumbnails, thumbnails.values.toList());
    final modifiedById = {
      for (final asset in missing) asset.id: _modifiedMillis(asset),
    };

    final fresh = <String, ({int modified, int hash})>{};
    for (var i = 0; i < ids.length; i++) {
      final hash = computed[i];
      if (hash == null) continue;
      fresh[ids[i]] = (modified: modifiedById[ids[i]]!, hash: hash);
    }
    await _cache.saveAll(fresh);
    return {for (final entry in fresh.entries) entry.key: entry.value.hash};
  }

  DuplicateGroup _buildGroup(List<MediaItem> items) {
    final keeper = chooseKeeper(items);
    return DuplicateGroup(
      items: [keeper, ...items.where((item) => item != keeper)],
    );
  }
}
