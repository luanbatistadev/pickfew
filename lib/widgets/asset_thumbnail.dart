import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../services/photo_source.dart';
import '../theme/app_colors.dart';

typedef ThumbnailLoader =
    Future<Uint8List?> Function(AssetEntity asset, int widthPx, int heightPx);

Future<Uint8List?> localThumbnailLoader(
  AssetEntity asset,
  int widthPx,
  int heightPx,
) async {
  try {
    return await localThumbnailData(asset, ThumbnailSize(widthPx, heightPx));
  } catch (_) {
    return null;
  }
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

  static String keyFor(String id, int widthPx, int heightPx) =>
      '$id@${widthPx}x$heightPx';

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

  final _inFlight = <String, Future<Uint8List?>>{};
  var _generation = 0;

  Future<Uint8List?> load(
    AssetEntity asset,
    int widthPx,
    int heightPx,
    ThumbnailLoader loader,
  ) {
    final key = keyFor(asset.id, widthPx, heightPx);
    final cached = get(key);
    if (cached != null) return Future.value(cached);
    final running = _inFlight[key];
    if (running != null) return running;
    final generation = _generation;
    late final Future<Uint8List?> future;
    future = _fetch(key, asset, widthPx, heightPx, loader, generation)
        .whenComplete(() {
          if (identical(_inFlight[key], future)) _inFlight.remove(key);
        });
    _inFlight[key] = future;
    return future;
  }

  Future<Uint8List?> _fetch(
    String key,
    AssetEntity asset,
    int widthPx,
    int heightPx,
    ThumbnailLoader loader,
    int generation,
  ) async {
    await Future<void>.value();
    try {
      final data = await loader(asset, widthPx, heightPx);
      if (data != null && generation == _generation) put(key, data);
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

class AssetThumbnail extends StatefulWidget {
  const AssetThumbnail({
    super.key,
    required this.asset,
    this.fit = BoxFit.cover,
    this.loader = localThumbnailLoader,
  });

  final AssetEntity asset;
  final BoxFit fit;
  final ThumbnailLoader loader;

  @override
  State<AssetThumbnail> createState() => _AssetThumbnailState();
}

class _AssetThumbnailState extends State<AssetThumbnail> {
  String? _key;
  Uint8List? _data;
  bool _visible = false;

  void _resolve(int widthPx, int heightPx) {
    final key = ThumbnailMemoryCache.keyFor(widget.asset.id, widthPx, heightPx);
    if (key == _key) return;
    _key = key;
    final cached = ThumbnailMemoryCache.instance.get(key);
    if (cached != null) {
      _data = cached;
      _visible = true;
      return;
    }
    ThumbnailMemoryCache.instance
        .load(widget.asset, widthPx, heightPx, widget.loader)
        .then((data) {
          if (data == null) return;
          if (!mounted || _key != key) return;
          setState(() => _data = data);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _key == key) setState(() => _visible = true);
          });
        });
  }

  @override
  void didUpdateWidget(AssetThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id) {
      _key = null;
      _data = null;
      _visible = false;
    }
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
          ],
        );
      },
    );
  }
}
