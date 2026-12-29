import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/media_item.dart';
import 'blur_detection_service.dart';
import 'category_summary.dart';
import 'category_summary_cache.dart';
import 'device_info_channel.dart';
import 'duplicate_detector_service.dart';
import 'kept_media_service.dart';
import 'screenshot_detector_service.dart';

const largeVideoBytes = 100 * 1024 * 1024;
const _videoBatchSize = 100;
const _longVideoLimit = 300;
const _batchPause = Duration(milliseconds: 30);
const _scanOrder = [
  CategoryId.screenshots,
  CategoryId.largeVideos,
  CategoryId.duplicates,
  CategoryId.blurry,
];

typedef SizedMedia = ({MediaItem item, int bytes, int cloudBytes});

typedef ScanProgress = ({
  CategoryId category,
  int done,
  int total,
  bool paused,
});

class CategoryScanner with WidgetsBindingObserver {
  final summaries = ValueNotifier<Map<CategoryId, CategorySummary>>({});
  final freeableBytes = ValueNotifier(0);
  final freeableCloudBytes = ValueNotifier(0);
  final freeableKnown = ValueNotifier(false);
  final scanProgress = ValueNotifier<ScanProgress?>(null);
  final isScanning = ValueNotifier(false);
  final permissionDenied = ValueNotifier(false);

  final DeviceInfoChannel _device;
  final CategorySummaryCache _cache;
  final bool _ownsCache;
  final Future<bool> Function() _requestPermission;
  final Stream<ScreenshotScanProgress> Function() _screenshots;
  final Stream<DuplicateScanProgress> Function() _duplicates;
  final Stream<BlurryScanProgress> Function() _blurry;
  final Stream<List<AssetEntity>> Function() _videoBatches;
  final KeptMediaService _kept = KeptMediaService();

  final _queue = <CategoryId>[];
  final _found = <CategoryId, Map<String, SizedMedia>>{};
  Future<void>? _cacheReady;
  StreamSubscription<void>? _subscription;
  StreamSubscription<ThermalLevel>? _thermal;
  Completer<void>? _current;
  CategoryId? _active;
  bool _paused = false;
  bool _held = false;
  bool _stopped = false;
  bool _thermalStopped = false;
  bool _disposed = false;

  CategoryScanner({
    DeviceInfoChannel? device,
    CategorySummaryCache? cache,
    Future<bool> Function()? requestPermission,
    Stream<ScreenshotScanProgress> Function()? screenshots,
    Stream<DuplicateScanProgress> Function()? duplicates,
    Stream<BlurryScanProgress> Function()? blurry,
    Stream<List<AssetEntity>> Function()? videoBatches,
  }) : _device = device ?? DeviceInfoChannel(),
       _cache = cache ?? CategorySummaryCache(),
       _ownsCache = cache == null,
       _requestPermission = requestPermission ?? _requestPhotoPermission,
       _screenshots =
           screenshots ?? ScreenshotDetectorService().detectScreenshotsStream,
       _duplicates =
           duplicates ?? DuplicateDetectorService().detectDuplicatesStream,
       _blurry = blurry ?? BlurDetectionService().detectBlurryPhotosStream,
       _videoBatches =
           videoBatches ??
           (Platform.isIOS ? _longVideoBatches(device) : _deviceVideoBatches) {
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> start() => _run(_scanOrder);

  Future<void> rescan(CategoryId id) => _run([id]);

  Future<bool> requestAccess() async {
    final granted = await _requestPermission();
    if (!_disposed) permissionDenied.value = !granted;
    return granted;
  }

  void pause() {
    if (_paused) return;
    _paused = true;
    _subscription?.pause();
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    _subscription?.resume();
  }

  void hold() {
    if (_held) return;
    _held = true;
    _subscription?.pause();
  }

  void release() {
    if (!_held) return;
    _held = false;
    _subscription?.resume();
  }

  Stream<List<SizedMedia>> largeVideos() async* {
    final known = _found[CategoryId.largeVideos];
    if (known != null && _active != CategoryId.largeVideos) {
      yield _bySize([
        for (final entry in known.values)
          if (!_kept.isKept(entry.item.asset.id)) entry,
      ]);
      return;
    }
    final found = <SizedMedia>[];
    await for (final batch in _videoBatches()) {
      for (final entry in await _sized(_eligible(batch))) {
        if (_total(entry) >= largeVideoBytes) found.add(entry);
      }
      yield _bySize(found);
    }
  }

  void forgetLargeVideos(Set<String> ids) =>
      _found[CategoryId.largeVideos]?.removeWhere((id, _) => ids.contains(id));

  List<SizedMedia> _bySize(List<SizedMedia> entries) =>
      [...entries]..sort((a, b) => _total(b).compareTo(_total(a)));

  int _total(SizedMedia entry) => entry.bytes + entry.cloudBytes;

  Future<List<SizedMedia>> _sized(List<MediaItem> items) async {
    final sizes = await _device.fileSizes(_idsOf(items));
    return [
      for (final item in items)
        (
          item: item,
          bytes: sizes.local[item.asset.id] ?? 0,
          cloudBytes: sizes.cloud[item.asset.id] ?? 0,
        ),
    ];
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
    unawaited(_thermal?.cancel());
    summaries.dispose();
    freeableBytes.dispose();
    freeableCloudBytes.dispose();
    freeableKnown.dispose();
    scanProgress.dispose();
    isScanning.dispose();
    permissionDenied.dispose();
  }

  Future<void> _run(List<CategoryId> ids) async {
    for (final id in ids) {
      if (!_queue.contains(id)) _queue.add(id);
    }
    if (isScanning.value) return;
    isScanning.value = true;
    _stopped = false;
    try {
      if (_ownsCache) await (_cacheReady ??= _cache.init());
      if (_stopped) return;
      summaries.value = {..._cache.all(), ...summaries.value};
      if (_found.isEmpty) {
        freeableBytes.value = _cache.freeableBytes ?? 0;
        freeableCloudBytes.value = _cache.freeableCloudBytes;
      }
      if (_cache.freeableBytes != null) freeableKnown.value = true;

      final granted = await requestAccess();
      if (_stopped || !granted) return;

      _thermal ??= _device.thermalChanges().listen(_onThermal);
      while (_queue.isNotEmpty && !_stopped) {
        await _scan(_queue.removeAt(0));
      }
    } finally {
      _queue.clear();
      _subscription = null;
      if (!_thermalStopped) {
        unawaited(_thermal?.cancel());
        _thermal = null;
      }
      if (!_disposed) {
        isScanning.value = false;
        final last = scanProgress.value;
        scanProgress.value = _thermalStopped && last != null
            ? (
                category: last.category,
                done: last.done,
                total: last.total,
                paused: true,
              )
            : null;
      }
    }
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

  void _stop() {
    _stopped = true;
    unawaited(_subscription?.cancel());
    final current = _current;
    if (current != null && !current.isCompleted) current.complete();
  }

  Future<void> _scan(CategoryId id) async {
    final hasCache = summaries.value.containsKey(id);
    final found = <String, SizedMedia>{};
    final done = _current = Completer<void>();
    _report(id, 0, 0);
    var failed = false;
    _subscription = _candidates(id)
        .asyncMap((items) => _absorb(id, items, found, hasCache))
        .listen(
          null,
          onError: (Object e) {
            failed = true;
            debugPrint('Category ${id.name} failed: $e');
          },
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
        );
    if (_paused) _subscription!.pause();
    if (_held) _subscription!.pause();
    _active = id;
    await done.future;
    _active = null;
    if (_stopped) return;

    final summary = _summaryOf(id, found);
    summaries.value = {...summaries.value, id: summary};
    _found[id] = found;
    _publishFreeable();
    if (failed) return;
    await _cache.save(summary);
    if (_found.length == CategoryId.values.length) {
      await _cache.saveFreeable(
        freeableBytes.value,
        cloudBytes: freeableCloudBytes.value,
      );
    }
  }

  void _publishFreeable() {
    final complete = _found.length == CategoryId.values.length;
    if (complete) freeableKnown.value = true;
    if (!complete && _cache.freeableBytes != null) return;
    final union = <String, SizedMedia>{
      for (final found in _found.values) ...found,
    };
    freeableBytes.value = union.values.fold(0, (sum, e) => sum + e.bytes);
    freeableCloudBytes.value = union.values.fold(
      0,
      (sum, e) => sum + e.cloudBytes,
    );
  }

  Stream<List<MediaItem>> _candidates(CategoryId id) {
    switch (id) {
      case CategoryId.screenshots:
        return _screenshots().map((progress) {
          _report(id, progress.current, progress.total);
          return _unlessFailed(progress.error, [
            for (final group in progress.groups.values) ...group.items,
          ]);
        });
      case CategoryId.largeVideos:
        var seen = 0;
        return _videoBatches().map((batch) {
          _report(id, seen += batch.length, 0);
          return _eligible(batch);
        });
      case CategoryId.duplicates:
        return _duplicates().map((progress) {
          _report(id, progress.current, progress.total);
          return _suggestedDeletions(progress);
        });
      case CategoryId.blurry:
        return _blurry().map((progress) {
          _report(id, progress.current, progress.total);
          return _unlessFailed(progress.error, [
            for (final photo in progress.blurryPhotos) photo.item,
          ]);
        });
    }
  }

  void _report(CategoryId id, int done, int total) {
    if (_disposed) return;
    scanProgress.value = (
      category: id,
      done: done,
      total: total,
      paused: false,
    );
  }

  List<MediaItem> _unlessFailed(String? error, List<MediaItem> items) {
    if (error != null) throw StateError(error);
    return items;
  }

  List<MediaItem> _suggestedDeletions(DuplicateScanProgress progress) {
    _unlessFailed(progress.error, const []);
    final group = progress.newGroup;
    if (group == null) return const [];
    final ids = group.suggestedDeletions.toSet();
    return group.items.where((item) => ids.contains(item.asset.id)).toList();
  }

  Future<void> _absorb(
    CategoryId id,
    List<MediaItem> items,
    Map<String, SizedMedia> found,
    bool hasCache,
  ) async {
    final fresh = items
        .where(
          (item) => !item.asset.isFavorite && !found.containsKey(item.asset.id),
        )
        .toList();
    if (fresh.isNotEmpty) {
      final sized = await _sized(fresh);
      if (_stopped) return;
      for (final entry in sized) {
        if (id == CategoryId.largeVideos && _total(entry) < largeVideoBytes) {
          continue;
        }
        found[entry.item.asset.id] = entry;
      }
      if (!hasCache) {
        summaries.value = {...summaries.value, id: _summaryOf(id, found)};
        _found[id] = found;
        _publishFreeable();
      }
    }
    if (id != CategoryId.duplicates) await Future.delayed(_batchPause);
  }

  CategorySummary _summaryOf(CategoryId id, Map<String, SizedMedia> found) {
    final entries = found.values.toList();
    if (id == CategoryId.largeVideos) {
      entries.sort((a, b) => _total(b).compareTo(_total(a)));
    }
    final cover = entries
        .where((entry) => !_kept.isKept(entry.item.asset.id))
        .firstOrNull;
    return CategorySummary(
      id: id,
      count: entries.length,
      bytes: entries.fold(0, (sum, entry) => sum + entry.bytes),
      cloudBytes: entries.fold(0, (sum, entry) => sum + entry.cloudBytes),
      coverAssetId: cover?.item.asset.id,
      updatedAt: DateTime.now(),
    );
  }

  List<MediaItem> _eligible(List<AssetEntity> batch) => [
    for (final asset in batch)
      if (!asset.isFavorite && !_kept.isKept(asset.id))
        MediaItem.fromAsset(asset),
  ];

  List<String> _idsOf(List<MediaItem> items) => [
    for (final item in items) item.asset.id,
  ];
}

Future<bool> _requestPhotoPermission() async =>
    (await PhotoManager.requestPermissionExtend()).hasAccess;

Stream<List<AssetEntity>> Function() _longVideoBatches(
  DeviceInfoChannel? device,
) => () async* {
  final ids = await (device ?? DeviceInfoChannel()).longVideos(_longVideoLimit);
  for (var start = 0; start < ids.length; start += _videoBatchSize) {
    final slice = ids.sublist(start, min(start + _videoBatchSize, ids.length));
    final assets = await Future.wait(slice.map(AssetEntity.fromId));
    yield assets.nonNulls.toList();
  }
};

Stream<List<AssetEntity>> _deviceVideoBatches() async* {
  final albums = await PhotoManager.getAssetPathList(
    type: RequestType.video,
    hasAll: true,
  );
  if (albums.isEmpty) return;
  final album = albums.first;
  final total = await album.assetCountAsync;
  for (var start = 0; start < total; start += _videoBatchSize) {
    yield await album.getAssetListRange(
      start: start,
      end: min(start + _videoBatchSize, total),
    );
  }
}
