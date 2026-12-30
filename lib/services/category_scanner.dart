import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/media_item.dart';
import 'analytics.dart';
import 'asset_store.dart';
import 'blur_detection_service.dart';
import 'category_summary.dart';
import 'device_info_channel.dart';
import 'duplicate_detector_service.dart';
import 'image_hash.dart';
import 'kept_media_service.dart';
import 'photo_source.dart';
import 'screenshot_detector_service.dart';

const largeVideoBytes = 100 * 1024 * 1024;
const _sizeChunk = 200;
const _imageChunk = 24;
const _thumbnailConcurrency = 4;
const _verifyConcurrency = 8;
const _verifyChunkMembers = 200;
const _flushRows = 500;
const _maxAttempts = 3;
const _stampPage = 500;
const _chunkPause = Duration(milliseconds: 30);
const _changeDebounce = Duration(seconds: 2);
const _changeMaxWait = Duration(seconds: 5);
const _hashThumbnail = ThumbnailSize.square(64);
const _blurThumbnail = ThumbnailSize.square(blurAnalysisSize);
const _verifyThumbnail = ThumbnailSize.square(256);

typedef SizedMedia = ({MediaItem item, int bytes, int cloudBytes});

typedef ScanProgress = ({int done, int total, bool paused});

typedef ImageAnalysis = ({int? hash, double? blur});

typedef ImageAnalyzer =
    Future<Map<String, ImageAnalysis>> Function(List<AssetRecord> images);

typedef GroupVerifier =
    Future<List<List<String>>> Function(List<List<String>> candidates);

class CategoryScanner with WidgetsBindingObserver {
  final summaries = ValueNotifier<Map<CategoryId, CategorySummary>>({});
  final freeableBytes = ValueNotifier(0);
  final freeableCloudBytes = ValueNotifier(0);
  final freeableKnown = ValueNotifier(false);
  final scanProgress = ValueNotifier<ScanProgress?>(null);
  final isScanning = ValueNotifier(false);
  final permissionDenied = ValueNotifier(false);

  final DeviceInfoChannel _device;
  final AssetStore _store;
  final bool _ownsStore;
  final Future<bool> Function() _requestPermission;
  final ImageAnalyzer _analyze;
  final GroupVerifier _verify;
  final Future<List<AssetRecord>> Function() _fallbackStamps;
  final KeptMediaService _kept = KeptMediaService();
  final _clock = Stopwatch()..start();
  final _forgotten = <String>{};
  final _failed = <String>{};

  Future<void>? _loaded;
  Future<void>? _running;
  List<List<String>> _duplicateGroups = const [];
  StreamSubscription<ThermalLevel>? _thermal;
  StreamSubscription<void>? _library;
  Timer? _debounce;
  Timer? _maxWait;
  Completer<void>? _gate;
  var _unverified = 0;
  var _done = 0;
  var _total = 0;
  bool _again = false;
  bool _detected = false;
  bool _paused = false;
  bool _held = false;
  bool _stopped = false;
  bool _thermalStopped = false;
  bool _disposed = false;

  CategoryScanner({
    DeviceInfoChannel? device,
    AssetStore? store,
    Future<bool> Function()? requestPermission,
    ImageAnalyzer? analyze,
    GroupVerifier? verify,
    Future<List<AssetRecord>> Function()? fallbackStamps,
  }) : _device = device ?? DeviceInfoChannel(),
       _store = store ?? AssetStore(),
       _ownsStore = store == null,
       _requestPermission = requestPermission ?? _requestPhotoPermission,
       _analyze = analyze ?? analyzeImages,
       _verify = verify ?? verifyCandidates,
       _fallbackStamps = fallbackStamps ?? photoManagerStamps {
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> start() => _sync();

  Future<void> rescan(CategoryId id) => _sync();

  Future<bool> requestAccess() async {
    final granted = await _requestPermission();
    if (!_disposed) permissionDenied.value = !granted;
    return granted;
  }

  void pause() {
    _paused = true;
  }

  void resume() {
    _paused = false;
    _openGate();
  }

  void hold() {
    _held = true;
  }

  void release() {
    _held = false;
    _openGate();
  }

  Stream<List<SizedMedia>> largeVideos() async* {
    yield [
      for (final record in _largeVideos())
        (
          item: MediaItem.fromAsset(_entityOf(record)),
          bytes: record.bytes ?? 0,
          cloudBytes: record.cloud ?? 0,
        ),
    ];
  }

  List<DuplicateGroup> duplicateGroups() => [
    for (final group in _duplicateGroups) ?_groupOf(group),
  ];

  List<BlurryPhoto> blurryPhotos() => [
    for (final record in _newestFirst(_isBlurry))
      BlurryPhoto(item: _itemOf(record), blurScore: record.blur!),
  ]..sort((a, b) => a.blurScore.compareTo(b.blurScore));

  Map<ScreenshotAge, ScreenshotGroup> screenshotGroups() {
    final now = DateTime.now();
    final groups = <ScreenshotAge, ScreenshotGroup>{};
    for (final record in _newestFirst((r) => r.isScreenshot)) {
      final age = screenshotAgeOf(
        DateTime.fromMillisecondsSinceEpoch(record.created),
        now,
      );
      groups
          .putIfAbsent(age, () => ScreenshotGroup(age: age, items: []))
          .items
          .add(_itemOf(record));
    }
    return groups;
  }

  int sizeOf(String id) => _store.records[id]?.totalBytes ?? 0;

  void forget(Set<String> ids) {
    _forgotten.addAll(ids);
    _publish();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        pause();
      case AppLifecycleState.resumed:
        resume();
      default:
        break;
    }
  }

  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _debounce?.cancel();
    _maxWait?.cancel();
    unawaited(_thermal?.cancel());
    unawaited(_library?.cancel());
    summaries.dispose();
    freeableBytes.dispose();
    freeableCloudBytes.dispose();
    freeableKnown.dispose();
    scanProgress.dispose();
    isScanning.dispose();
    permissionDenied.dispose();
  }

  Future<void> _sync() {
    if (_disposed) return Future.value();
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    _stopped = false;
    return _running = _runUntilSettled();
  }

  Future<void> _runUntilSettled() async {
    try {
      do {
        _again = false;
        await _run();
      } while (_again && !_stopped && !_disposed);
    } finally {
      _running = null;
    }
  }

  Future<void> _run() async {
    isScanning.value = true;
    try {
      await (_loaded ??= _load());
      if (_stopped) return;
      final granted = await requestAccess();
      if (_stopped || !granted) return;

      _thermal ??= _device.thermalChanges().listen(_onThermal);
      _library ??= _device.libraryChanges().listen((_) => _onLibraryChanged());
      await _detectChanges();
      if (_stopped) return;
      await _drain();
      if (_stopped) return;
      await _regroup(verifyMissing: true);
      if (!_stopped && !_store.complete) {
        await _store.write(const [], markComplete: true);
        Analytics.scanDone(
          assets: _store.records.length,
          ms: _clock.elapsedMilliseconds,
        );
        _publish();
      }
      _log('queue empty');
    } finally {
      if (!_thermalStopped) {
        unawaited(_thermal?.cancel());
        _thermal = null;
      }
      if (!_disposed) {
        isScanning.value = false;
        scanProgress.value = _thermalStopped && _total > 0
            ? (done: _done, total: _total, paused: true)
            : null;
      }
    }
  }

  Future<void> _load() async {
    if (_ownsStore) await _store.open();
    await _regroup(verifyMissing: false);
    _log('cached results, ${_store.records.length} assets');
  }

  void _log(String message) {
    if (kReleaseMode) return;
    debugPrint('Pickfew scan: $message at ${_clock.elapsedMilliseconds} ms');
  }

  void _onThermal(ThermalLevel level) {
    if (level == ThermalLevel.serious || level == ThermalLevel.critical) {
      if (!isScanning.value) return;
      _thermalStopped = true;
      _stop();
      return;
    }
    if (!_thermalStopped || isScanning.value || _disposed) return;
    _thermalStopped = false;
    unawaited(start());
  }

  void _onLibraryChanged() {
    _debounce?.cancel();
    _debounce = Timer(_changeDebounce, _syncLibraryChange);
    _maxWait ??= Timer(_changeMaxWait, _syncLibraryChange);
  }

  void _syncLibraryChange() {
    _debounce?.cancel();
    _maxWait?.cancel();
    _debounce = null;
    _maxWait = null;
    if (!_disposed && !_thermalStopped) unawaited(_sync());
  }

  void _stop() {
    _stopped = true;
    _openGate();
  }

  void _openGate() {
    final gate = _gate;
    _gate = null;
    if (gate != null && !gate.isCompleted) gate.complete();
  }

  Future<void> _waitGate() async {
    while ((_paused || _held) && !_stopped) {
      await (_gate ??= Completer<void>()).future;
    }
  }

  Future<void> _detectChanges() async {
    final change = await _device.changesSince(_store.token);
    if (_stopped) return;
    if (change != null && !change.full) {
      final stamps = change.changed.isEmpty
          ? const <AssetRecord>[]
          : await _device.assetStamps(change.changed);
      if (stamps != null) {
        await _apply(
          diffStamps(
            _store.records,
            stamps,
            scope: {...change.changed, ...change.deleted},
          ),
          change.token,
        );
        return;
      }
    }
    if (!_store.complete) _report(0, 0);
    final stamps = await _device.assetStamps() ?? await _fallbackStamps();
    if (_stopped) return;
    await _apply(diffStamps(_store.records, stamps), change?.token);
  }

  Future<void> _apply(StampDiff diff, Uint8List? token) async {
    final changed = {
      ...diff.deletes,
      for (final row in diff.upserts)
        if (_store.records[row.id]?.modified != row.modified) row.id,
    };
    final stale = changed.isEmpty
        ? const <String>{}
        : {
            for (final candidate in _store.verified.keys)
              if (candidate.split('|').any(changed.contains)) candidate,
          };
    await _store.write(
      diff.upserts,
      deletes: diff.deletes,
      dropVerified: stale,
      newToken: token,
    );
    _detected = true;
    if (diff.upserts.isNotEmpty || diff.deletes.isNotEmpty) {
      await _regroup(verifyMissing: false);
    }
    _log(
      '${diff.upserts.length} changed, ${diff.deletes.length} deleted, '
      'queue ${_store.records.values.where((r) => !r.analyzed).length}',
    );
  }

  Future<void> _drain() async {
    final records = _store.records.values;
    final unsized = [
      for (final r in records)
        if (!r.analyzed && !r.sized) r.id,
    ];
    final images = [
      for (final r in records)
        if (!r.analyzed && r.isImage && !_failed.contains(r.id)) r.id,
    ];
    final imageIds = images.toSet();
    _total = {...unsized, ...images}.length;
    _done = 0;
    if (_total == 0) return;
    _report(_done, _total);

    final buffer = <String, AssetRecord>{};
    AssetRecord? current(String id) => buffer[id] ?? _store.records[id];

    for (var start = 0; start < unsized.length; start += _sizeChunk) {
      if (!await _proceed(buffer)) return;
      final chunk = unsized.sublist(
        start,
        min(start + _sizeChunk, unsized.length),
      );
      final sizes = await _device.fileSizes(chunk);
      for (final id in chunk) {
        final record = current(id);
        if (record == null) continue;
        buffer[id] = record.withAnalysis(
          bytes: sizes.local[id] ?? 0,
          cloud: sizes.cloud[id] ?? 0,
          analyzed: record.isImage ? null : true,
        );
      }
      _report(
        _done += chunk.where((id) => !imageIds.contains(id)).length,
        _total,
      );
    }

    for (var start = 0; start < images.length; start += _imageChunk) {
      if (!await _proceed(buffer)) return;
      final chunk = [
        for (final id in images.sublist(
          start,
          min(start + _imageChunk, images.length),
        ))
          ?current(id),
      ];
      final results = await _analyze(chunk);
      for (final record in chunk) {
        final result = results[record.id];
        final failed =
            (record.hash ?? result?.hash) == null || result?.blur == null;
        final attempts = record.attempts + (failed ? 1 : 0);
        if (failed) _failed.add(record.id);
        buffer[record.id] = record.withAnalysis(
          hash: result?.hash,
          blur: result?.blur,
          attempts: attempts,
          analyzed: !failed || attempts >= _maxAttempts,
        );
      }
      _report(_done += chunk.length, _total);
      await Future.delayed(_chunkPause);
    }
    await _flush(buffer);
  }

  Future<bool> _proceed(Map<String, AssetRecord> buffer) async {
    if (buffer.length >= _flushRows || _paused || _held || _stopped) {
      await _flush(buffer);
    }
    await _waitGate();
    return !_stopped;
  }

  Future<void> _flush(Map<String, AssetRecord> buffer) async {
    if (buffer.isEmpty) return;
    final rows = [
      for (final row in buffer.values)
        if (_store.records.containsKey(row.id)) row,
    ];
    buffer.clear();
    await _store.write(rows);
    _publish();
  }

  void _report(int done, int total) {
    if (_disposed) return;
    scanProgress.value = (done: done, total: total, paused: false);
  }

  Future<void> _regroup({required bool verifyMissing}) async {
    final images = [
      for (final r in _store.records.values)
        if (r.isImage && r.hash != null && !_kept.isKept(r.id)) r,
    ]..sort((a, b) => b.created.compareTo(a.created));
    final hashed = [
      for (final r in images)
        HashedPhoto(id: r.id, hash: r.hash!, width: r.width, height: r.height),
    ];
    final candidates = hashed.length < 2
        ? const <List<String>>[]
        : await compute(groupDuplicates, hashed);
    if (_disposed) return;

    var missing = [
      for (final candidate in candidates)
        if (!_store.verified.containsKey(candidateKey(candidate))) candidate,
    ];
    _unverified = missing.length;
    _duplicateGroups = _verifiedGroups(candidates);
    _publish();
    if (!verifyMissing) return;

    final keys = {for (final candidate in candidates) candidateKey(candidate)};
    var changed = _store.verified.keys.any((key) => !keys.contains(key));
    _store.verified.removeWhere((key, _) => !keys.contains(key));
    while (missing.isNotEmpty) {
      await _waitGate();
      if (_stopped) break;
      final chunk = <List<String>>[];
      var members = 0;
      while (missing.isNotEmpty && members < _verifyChunkMembers) {
        members += missing.first.length;
        chunk.add(missing.removeAt(0));
      }
      final owners = {
        for (final candidate in chunk)
          for (final id in candidate) id: candidateKey(candidate),
      };
      for (final candidate in chunk) {
        _store.verified[candidateKey(candidate)] = [];
      }
      for (final group in await _verify(chunk)) {
        if (group.length > 1) _store.verified[owners[group.first]]?.add(group);
      }
      changed = true;
      _unverified = missing.length;
      _duplicateGroups = _verifiedGroups(candidates);
      _publish();
    }
    if (changed) await _store.saveVerified();
  }

  List<List<String>> _verifiedGroups(List<List<String>> candidates) => [
    for (final candidate in candidates)
      ...?_store.verified[candidateKey(candidate)],
  ];

  bool _eligible(AssetRecord record) =>
      !record.favorite &&
      !_kept.isKept(record.id) &&
      !_forgotten.contains(record.id);

  List<AssetRecord> _largeVideos() => [
    for (final r in _store.records.values)
      if (r.isVideo && r.totalBytes >= largeVideoBytes && _eligible(r)) r,
  ]..sort((a, b) => b.totalBytes.compareTo(a.totalBytes));

  List<AssetRecord> _newestFirst(bool Function(AssetRecord) test) => [
    for (final r in _store.records.values)
      if (test(r) && _eligible(r)) r,
  ]..sort((a, b) => b.created.compareTo(a.created));

  bool _isBlurry(AssetRecord record) =>
      record.isImage && (record.blur ?? blurThreshold) < blurThreshold;

  MediaItem _itemOf(AssetRecord record) =>
      MediaItem.fromAsset(_entityOf(record));

  List<AssetRecord> _members(List<String> group) => [
    for (final id in group)
      if (_store.records[id] case final record?
          when !_kept.isKept(id) && !_forgotten.contains(id))
        record,
  ];

  AssetRecord _keeperOf(List<AssetRecord> members) {
    var keeper = members.first;
    for (final member in members.skip(1)) {
      if (_isBetterKeeper(member, keeper)) keeper = member;
    }
    return keeper;
  }

  DuplicateGroup? _groupOf(List<String> group) {
    final members = _members(group);
    if (members.length < 2) return null;
    final keeper = _keeperOf(members);
    return DuplicateGroup(
      items: [
        _itemOf(keeper),
        for (final member in members)
          if (member != keeper) _itemOf(member),
      ],
    );
  }

  Iterable<AssetRecord> _deletionsOf(List<String> group) {
    final members = _members(group);
    if (members.length < 2) return const [];
    final keeper = _keeperOf(members);
    return members.where((m) => m != keeper && !m.favorite);
  }

  bool _isBetterKeeper(AssetRecord a, AssetRecord b) {
    if (a.favorite != b.favorite) return a.favorite;
    return a.width * a.height > b.width * b.height;
  }

  void _publish() {
    if (_disposed) return;
    final records = _store.records.values;
    final found = {
      CategoryId.screenshots: _newestFirst((r) => r.isScreenshot),
      CategoryId.largeVideos: _largeVideos(),
      CategoryId.blurry: _newestFirst(_isBlurry),
      CategoryId.duplicates: [
        for (final group in _duplicateGroups) ..._deletionsOf(group),
      ],
    };
    final unsizedVideo = records.any((r) => r.isVideo && !r.sized);
    final pendingImage = records.any(
      (r) => r.isImage && !r.analyzed && !_failed.contains(r.id),
    );
    bool ready(CategoryId id) =>
        _store.complete ||
        _detected &&
            switch (id) {
              CategoryId.screenshots => true,
              CategoryId.largeVideos => !unsizedVideo,
              CategoryId.blurry => !pendingImage,
              CategoryId.duplicates => !pendingImage && _unverified == 0,
            };

    final next = {
      for (final MapEntry(key: id, value: entries) in found.entries)
        if (entries.isNotEmpty || ready(id))
          id: CategorySummary(
            id: id,
            count: entries.length,
            bytes: entries.fold(0, (sum, r) => sum + (r.bytes ?? 0)),
            cloudBytes: entries.fold(0, (sum, r) => sum + (r.cloud ?? 0)),
            coverAssetId: entries.firstOrNull?.id,
          ),
    };
    if (!mapEquals(summaries.value, next)) summaries.value = next;
    final union = {
      for (final entries in found.values)
        for (final r in entries) r.id: r,
    };
    freeableBytes.value = union.values.fold(0, (s, r) => s + (r.bytes ?? 0));
    freeableCloudBytes.value = union.values.fold(
      0,
      (s, r) => s + (r.cloud ?? 0),
    );
    if (CategoryId.values.every(ready)) freeableKnown.value = true;
  }
}

Future<bool> _requestPhotoPermission() async =>
    (await PhotoManager.requestPermissionExtend()).hasAccess;

AssetEntity _entityOf(AssetRecord record) => AssetEntity(
  id: record.id,
  typeInt: record.kind,
  width: record.width,
  height: record.height,
  duration: record.duration ~/ 1000,
  isFavorite: record.favorite,
  createDateSecond: record.created ~/ 1000,
  modifiedDateSecond: record.modified ~/ 1000,
);

Future<Uint8List?> _thumbnail(AssetEntity asset, ThumbnailSize size) async {
  try {
    return await localThumbnailData(asset, size, allowDegraded: false);
  } catch (e) {
    debugPrint('Skipping asset ${asset.id}: $e');
    return null;
  }
}

Future<Map<String, ImageAnalysis>> analyzeImages(
  List<AssetRecord> images,
) async {
  final thumbnails = <({Uint8List? small, Uint8List? large})>[];
  for (var start = 0; start < images.length; start += _thumbnailConcurrency) {
    final chunk = images.skip(start).take(_thumbnailConcurrency);
    thumbnails.addAll(
      await Future.wait(
        chunk.map((record) async {
          final asset = _entityOf(record);
          return (
            small: record.hash == null
                ? await _thumbnail(asset, _hashThumbnail)
                : null,
            large: await _thumbnail(asset, _blurThumbnail),
          );
        }),
      ),
    );
  }
  final results = await compute(_analyzeThumbnails, thumbnails);
  return {for (var i = 0; i < images.length; i++) images[i].id: results[i]};
}

List<ImageAnalysis> _analyzeThumbnails(
  List<({Uint8List? small, Uint8List? large})> thumbnails,
) => [
  for (final thumbnail in thumbnails)
    (
      hash: thumbnail.small == null
          ? null
          : differenceHashFromBytes(thumbnail.small!),
      blur: thumbnail.large == null ? null : _safeBlurScore(thumbnail.large!),
    ),
];

double? _safeBlurScore(Uint8List bytes) {
  try {
    return blurScore(bytes);
  } catch (_) {
    return null;
  }
}

Future<List<List<String>>> verifyCandidates(
  List<List<String>> candidates,
) async {
  final ids = [for (final candidate in candidates) ...candidate];
  final thumbnails = <String, Uint8List>{};
  for (var start = 0; start < ids.length; start += _verifyConcurrency) {
    final chunk = ids.skip(start).take(_verifyConcurrency).toList();
    final results = await Future.wait(
      chunk.map(
        (id) => _thumbnail(
          AssetEntity(id: id, typeInt: kindImage, width: 0, height: 0),
          _verifyThumbnail,
        ),
      ),
    );
    for (var i = 0; i < chunk.length; i++) {
      final bytes = results[i];
      if (bytes != null) thumbnails[chunk[i]] = bytes;
    }
  }
  return compute(verifyGroups, (groups: candidates, thumbnails: thumbnails));
}

Future<List<AssetRecord>> photoManagerStamps() async {
  final albums = await PhotoManager.getAssetPathList(
    type: RequestType.common,
    hasAll: true,
    onlyAll: true,
  );
  if (albums.isEmpty) return const [];
  final album = albums.first;
  final total = await album.assetCountAsync;
  final stamps = <AssetRecord>[];
  for (var start = 0; start < total; start += _stampPage) {
    final assets = await album.getAssetListRange(
      start: start,
      end: min(start + _stampPage, total),
    );
    for (final asset in assets) {
      stamps.add(
        AssetRecord(
          id: asset.id,
          modified: asset.modifiedDateTime.millisecondsSinceEpoch,
          created: asset.createDateTime.millisecondsSinceEpoch,
          kind: asset.typeInt,
          isScreenshot: looksLikeScreenshot(asset.title ?? asset.relativePath),
          favorite: asset.isFavorite,
          width: asset.width,
          height: asset.height,
          duration: asset.duration * 1000,
        ),
      );
    }
  }
  return stamps;
}
