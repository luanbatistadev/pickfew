import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:photo_manager/photo_manager.dart';

import '../services/device_info_channel.dart';
import '../services/photo_source.dart';
import '../theme/app_colors.dart';

typedef ThumbnailLoader =
    Future<Thumbnail?> Function(
      AssetEntity asset,
      int widthPx,
      int heightPx,
      Future<void> cancelled,
    );

Future<Thumbnail?> localThumbnailLoader(
  AssetEntity asset,
  int widthPx,
  int heightPx,
  Future<void> cancelled,
) async {
  try {
    return await localThumbnail(
      asset,
      ThumbnailSize(widthPx, heightPx),
      cancelled: cancelled,
    );
  } catch (_) {
    return null;
  }
}

typedef SharpThumbnailLoader =
    Future<Uint8List?> Function(
      AssetEntity asset,
      int widthPx,
      int heightPx,
      Future<void> cancelled,
    );

Future<Uint8List?> sharpThumbnailLoader(
  AssetEntity asset,
  int widthPx,
  int heightPx,
  Future<void> cancelled,
) async {
  try {
    return await sharpThumbnailData(
      asset,
      ThumbnailSize(widthPx, heightPx),
      cancelled: cancelled,
    );
  } catch (_) {
    return null;
  }
}

const _sharpStep = 256;

({int width, int height}) sharpRequestSize(int widthPx, int heightPx) {
  final longest = widthPx > heightPx ? widthPx : heightPx;
  if (longest <= 0) return (width: widthPx, height: heightPx);
  final bucket = (longest + _sharpStep - 1) ~/ _sharpStep * _sharpStep;
  int scaled(int side) => (side * bucket + longest - 1) ~/ longest;
  return (width: scaled(widthPx), height: scaled(heightPx));
}

class ThumbnailMemoryCache {
  ThumbnailMemoryCache._(this.maxBytes);

  @visibleForTesting
  ThumbnailMemoryCache.withBudget(int maxBytes) : this._(maxBytes);

  static final instance = ThumbnailMemoryCache._(defaultMaxBytes);
  static const defaultMaxBytes = 50 * 1024 * 1024;

  final int maxBytes;
  var _bytes = 0;

  final _entries = <String, Uint8List>{};

  static String keyFor(
    String id,
    int widthPx,
    int heightPx, {
    bool sharp = false,
  }) => '$id@${widthPx}x$heightPx${sharp ? '#sharp' : ''}';

  Uint8List? best(String id, int widthPx, int heightPx) =>
      get(keyFor(id, widthPx, heightPx, sharp: true)) ??
      get(keyFor(id, widthPx, heightPx));

  Uint8List? get(String key) {
    final data = _entries.remove(key);
    if (data != null) _entries[key] = data;
    return data;
  }

  void put(String key, Uint8List data) {
    final old = _entries.remove(key);
    if (old != null) _bytes -= old.lengthInBytes;
    if (data.lengthInBytes > maxBytes) return;
    _entries[key] = data;
    _bytes += data.lengthInBytes;
    while (_bytes > maxBytes) {
      final oldest = _entries.keys.first;
      _bytes -= _entries.remove(oldest)!.lengthInBytes;
    }
  }

  final _inFlight = <String, _Flight>{};
  var _generation = 0;

  Future<Uint8List?> load(
    AssetEntity asset,
    int widthPx,
    int heightPx,
    ThumbnailLoader loader, {
    Future<void>? cancelled,
  }) {
    final key = keyFor(asset.id, widthPx, heightPx);
    final cached = best(asset.id, widthPx, heightPx);
    if (cached != null) return Future.value(cached);
    final flight =
        _inFlight[key] ?? _start(key, asset, widthPx, heightPx, loader);
    flight.join(cancelled);
    return flight.future;
  }

  _Flight _start(
    String key,
    AssetEntity asset,
    int widthPx,
    int heightPx,
    ThumbnailLoader loader,
  ) {
    final flight = _Flight();
    _inFlight[key] = flight;
    flight.future =
        _fetch(
          asset,
          widthPx,
          heightPx,
          loader,
          flight.cancel.future,
        ).whenComplete(() {
          if (identical(_inFlight[key], flight)) _inFlight.remove(key);
        });
    return flight;
  }

  Future<Uint8List?> _fetch(
    AssetEntity asset,
    int widthPx,
    int heightPx,
    ThumbnailLoader loader,
    Future<void> cancelled,
  ) async {
    final generation = _generation;
    await Future<void>.value();
    try {
      final thumbnail = await loader(asset, widthPx, heightPx, cancelled);
      if (thumbnail == null) return null;
      if (generation == _generation) {
        put(
          keyFor(asset.id, widthPx, heightPx, sharp: !thumbnail.degraded),
          thumbnail.bytes,
        );
      }
      return thumbnail.bytes;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> loadSharp(
    AssetEntity asset,
    int widthPx,
    int heightPx,
    SharpThumbnailLoader loader,
    Future<void> cancelled,
  ) async {
    final key = keyFor(asset.id, widthPx, heightPx, sharp: true);
    final cached = get(key);
    if (cached != null) return cached;
    final generation = _generation;
    final size = sharpRequestSize(widthPx, heightPx);
    try {
      final data = await loader(asset, size.width, size.height, cancelled);
      if (data == null || generation != _generation) return data;
      put(key, data);
      final local = _entries.remove(keyFor(asset.id, widthPx, heightPx));
      if (local != null) _bytes -= local.lengthInBytes;
      return data;
    } catch (_) {
      return null;
    }
  }

  void clear() {
    _generation++;
    _entries.clear();
    _bytes = 0;
    _inFlight.clear();
  }
}

Future<void> prefetchThumbnails(
  List<AssetEntity> assets,
  Size cellSize,
  double devicePixelRatio, {
  ThumbnailLoader loader = localThumbnailLoader,
}) async {
  final widthPx = (cellSize.width * devicePixelRatio).round();
  final heightPx = (cellSize.height * devicePixelRatio).round();
  for (final asset in assets) {
    await ThumbnailMemoryCache.instance.load(asset, widthPx, heightPx, loader);
  }
}

class _Flight {
  late final Future<Uint8List?> future;
  final cancel = Completer<void>();
  var _waiters = 0;
  var _pinned = false;

  void join(Future<void>? cancelled) {
    if (cancelled == null) {
      _pinned = true;
      return;
    }
    _waiters++;
    cancelled.then((_) {
      _waiters--;
      if (_waiters == 0 && !_pinned && !cancel.isCompleted) cancel.complete();
    });
  }
}

class AssetThumbnail extends StatefulWidget {
  const AssetThumbnail({
    super.key,
    required this.asset,
    this.fit = BoxFit.cover,
    this.loader = localThumbnailLoader,
    this.sharpLoader = sharpThumbnailLoader,
  });

  final AssetEntity asset;
  final BoxFit fit;
  final ThumbnailLoader loader;
  final SharpThumbnailLoader sharpLoader;

  @override
  State<AssetThumbnail> createState() => _AssetThumbnailState();
}

class _AssetThumbnailState extends State<AssetThumbnail> {
  String? _key;
  Uint8List? _data;
  bool _visible = false;
  Uint8List? _sharp;
  bool _sharpVisible = false;
  bool _sharpStarted = false;
  Completer<void>? _cancel;

  void _resolve(int widthPx, int heightPx) {
    final key = ThumbnailMemoryCache.keyFor(widget.asset.id, widthPx, heightPx);
    if (key == _key) return;
    _key = key;
    _cancelRequests();
    final cancel = _cancel = Completer<void>();
    final cache = ThumbnailMemoryCache.instance;
    final sharp = cache.get(
      ThumbnailMemoryCache.keyFor(
        widget.asset.id,
        widthPx,
        heightPx,
        sharp: true,
      ),
    );
    if (sharp != null) {
      _data = sharp;
      _visible = true;
      return;
    }
    final cached = cache.get(key);
    if (cached != null) {
      _data = cached;
      _visible = true;
      _startSharp(widthPx, heightPx, key);
      return;
    }
    cache
        .load(
          widget.asset,
          widthPx,
          heightPx,
          widget.loader,
          cancelled: cancel.future,
        )
        .then((data) {
          if (!mounted || _key != key) return;
          if (data != null) {
            setState(() => _data = data);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _key == key) setState(() => _visible = true);
            });
          }
          _startSharp(widthPx, heightPx, key);
        });
  }

  void _startSharp(int widthPx, int heightPx, String key) {
    final cancel = _cancel;
    if (!mounted || _key != key || _sharpStarted || cancel == null) return;
    final cache = ThumbnailMemoryCache.instance;
    final sharpKey = ThumbnailMemoryCache.keyFor(
      widget.asset.id,
      widthPx,
      heightPx,
      sharp: true,
    );
    final cachedSharp = cache.get(sharpKey);
    if (cachedSharp != null && identical(cachedSharp, _data)) return;
    if (Scrollable.recommendDeferredLoadingForContext(context)) {
      SchedulerBinding.instance.scheduleFrameCallback(
        (_) => _startSharp(widthPx, heightPx, key),
      );
      return;
    }
    _sharpStarted = true;
    cache
        .loadSharp(
          widget.asset,
          widthPx,
          heightPx,
          widget.sharpLoader,
          cancel.future,
        )
        .then((data) {
          if (data == null || cancel.isCompleted) return;
          if (!mounted || _key != key) return;
          setState(() => _sharp = data);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _key == key) setState(() => _sharpVisible = true);
          });
        });
  }

  void _cancelRequests() {
    final cancel = _cancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
    _cancel = null;
    _sharpStarted = false;
    _sharp = null;
    _sharpVisible = false;
  }

  @override
  void didUpdateWidget(AssetThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id) {
      _cancelRequests();
      _key = null;
      _data = null;
      _visible = false;
    }
  }

  @override
  void dispose() {
    _cancelRequests();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final widthPx = (constraints.maxWidth * dpr).round();
        final heightPx = (constraints.maxHeight * dpr).round();
        if (widthPx > 0 &&
            heightPx > 0 &&
            constraints.hasBoundedWidth &&
            constraints.hasBoundedHeight) {
          _resolve(widthPx, heightPx);
        }
        final data = _data;
        final sharp = _sharp;
        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppColors.placeholder),
            if (data != null)
              AnimatedOpacity(
                opacity: _visible ? 1 : 0,
                duration: const Duration(milliseconds: 150),
                child: Image.memory(
                  data,
                  fit: widget.fit,
                  gaplessPlayback: true,
                ),
              ),
            if (sharp != null)
              AnimatedOpacity(
                opacity: _sharpVisible ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: Image.memory(
                  sharp,
                  fit: widget.fit,
                  gaplessPlayback: true,
                ),
              ),
          ],
        );
      },
    );
  }
}
