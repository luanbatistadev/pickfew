import 'dart:async';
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
const _batchPause = Duration(milliseconds: 30);
const _scanOrder = [
  CategoryId.screenshots,
  CategoryId.largeVideos,
  CategoryId.duplicates,
  CategoryId.blurry,
];

typedef _Found = ({MediaItem item, int bytes});

class CategoryScanner with WidgetsBindingObserver {
  final summaries = ValueNotifier<Map<CategoryId, CategorySummary>>({});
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

  Future<void>? _cacheReady;
  StreamSubscription<void>? _subscription;
  Completer<void>? _current;
  bool _paused = false;
  bool _stopped = false;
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
       _videoBatches = videoBatches ?? _deviceVideoBatches {
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> start() async {
    if (isScanning.value) return;
    isScanning.value = true;
    _stopped = false;
    StreamSubscription<ThermalLevel>? thermal;
    try {
      if (_ownsCache) await (_cacheReady ??= _cache.init());
      if (_stopped) return;
      final cached = _cache.all();
      summaries.value = {...cached, ...summaries.value};

      final granted = await _requestPermission();
      if (_stopped) return;
      permissionDenied.value = !granted;
      if (!granted) return;

      thermal = _device.thermalChanges().listen((level) {
        if (level == ThermalLevel.serious || level == ThermalLevel.critical) {
          _stop();
        }
      });

      for (final id in _scanOrder) {
        if (_stopped) break;
        await _scan(id, cached.containsKey(id));
      }
    } finally {
      unawaited(thermal?.cancel());
      _subscription = null;
      if (!_disposed) isScanning.value = false;
    }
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

  Future<List<MediaItem>> largeVideos() async {
    final found = <_Found>[];
    await for (final batch in _videoBatches()) {
      final items = _eligible(batch);
      final sizes = await _device.localFileSizes(_idsOf(items));
      for (final item in items) {
        final bytes = sizes[item.asset.id] ?? 0;
        if (bytes >= largeVideoBytes) found.add((item: item, bytes: bytes));
      }
    }
    found.sort((a, b) => b.bytes.compareTo(a.bytes));
    return [for (final entry in found) entry.item];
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
    summaries.dispose();
    isScanning.dispose();
    permissionDenied.dispose();
  }

  void _stop() {
    _stopped = true;
    unawaited(_subscription?.cancel());
    final current = _current;
    if (current != null && !current.isCompleted) current.complete();
  }

  Future<void> _scan(CategoryId id, bool hasCache) async {
    final found = <String, _Found>{};
    final done = _current = Completer<void>();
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
    await done.future;
    if (_stopped) return;

    final summary = _summaryOf(id, found);
    summaries.value = {...summaries.value, id: summary};
    if (!failed) await _cache.save(summary);
  }

  Stream<List<MediaItem>> _candidates(CategoryId id) {
    switch (id) {
      case CategoryId.screenshots:
        return _screenshots().map(
          (progress) => _unlessFailed(progress.error, [
            for (final group in progress.groups.values) ...group.items,
          ]),
        );
      case CategoryId.largeVideos:
        return _videoBatches().map(_eligible);
      case CategoryId.duplicates:
        return _duplicates().map(_suggestedDeletions);
      case CategoryId.blurry:
        return _blurry().map(
          (progress) => _unlessFailed(progress.error, [
            for (final photo in progress.blurryPhotos) photo.item,
          ]),
        );
    }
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
    Map<String, _Found> found,
    bool hasCache,
  ) async {
    final fresh = items
        .where(
          (item) => !item.asset.isFavorite && !found.containsKey(item.asset.id),
        )
        .toList();
    if (fresh.isNotEmpty) {
      final sizes = await _device.localFileSizes(_idsOf(fresh));
      if (_stopped) return;
      for (final item in fresh) {
        final bytes = sizes[item.asset.id] ?? 0;
        if (id == CategoryId.largeVideos && bytes < largeVideoBytes) continue;
        found[item.asset.id] = (item: item, bytes: bytes);
      }
      if (!hasCache) {
        summaries.value = {...summaries.value, id: _summaryOf(id, found)};
      }
    }
    if (id != CategoryId.duplicates) await Future.delayed(_batchPause);
  }

  CategorySummary _summaryOf(CategoryId id, Map<String, _Found> found) {
    final entries = found.values.toList();
    if (id == CategoryId.largeVideos) {
      entries.sort((a, b) => b.bytes.compareTo(a.bytes));
    }
    final cover = entries
        .where((entry) => !_kept.isKept(entry.item.asset.id))
        .firstOrNull;
    return CategorySummary(
      id: id,
      count: entries.length,
      bytes: entries.fold(0, (sum, entry) => sum + entry.bytes),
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
