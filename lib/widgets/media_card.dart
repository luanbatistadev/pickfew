import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/photo_source.dart';
import '../theme/app_colors.dart';
import 'asset_thumbnail.dart';
import 'gradient_progress_indicator.dart';
import 'live_photo_preview.dart';
import 'media_zoom_page.dart';
import 'video_preview.dart';

Future<Uint8List?> loadCardThumbnail(
  BuildContext context,
  AssetEntity asset,
  Size box, {
  ThumbnailLoader loader = localThumbnailLoader,
}) {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  return ThumbnailMemoryCache.instance.load(
    asset,
    (box.width * dpr).round(),
    (box.height * dpr).round(),
    loader,
  );
}

Uint8List? cachedCardThumbnail(
  BuildContext context,
  AssetEntity asset,
  Size box,
) {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  return ThumbnailMemoryCache.instance.best(
    asset.id,
    (box.width * dpr).round(),
    (box.height * dpr).round(),
  );
}

void prefetchCardThumbnails(
  BuildContext context,
  List<MediaItem> items,
  int start,
  int count,
  Size box,
) {
  final end = (start + count).clamp(0, items.length);
  if (start >= end) return;
  prefetchThumbnails(
    [for (final item in items.sublist(start, end)) item.asset],
    box,
    MediaQuery.devicePixelRatioOf(context),
  );
}

class MediaCard extends StatefulWidget {
  final MediaItem mediaItem;
  final bool isFrontCard;
  final bool isFavorited;
  final VoidCallback? onFavorite;
  final Size boxSize;

  const MediaCard({
    super.key,
    required this.mediaItem,
    required this.boxSize,
    this.isFrontCard = false,
    this.isFavorited = false,
    this.onFavorite,
  });

  @override
  State<MediaCard> createState() => _MediaCardState();
}

class _MediaCardState extends State<MediaCard> {
  final _thumbnailNotifier = ValueNotifier<Uint8List?>(null);
  final _isSharingNotifier = ValueNotifier<bool>(false);
  final _shareButtonKey = GlobalKey();
  final _videoKey = GlobalKey<VideoPreviewState>();
  final _livePhotoKey = GlobalKey<LivePhotoPreviewState>();
  Completer<void>? _sharpCancel;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadData();
  }

  @override
  void didUpdateWidget(MediaCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaItem.asset.id == widget.mediaItem.asset.id &&
        oldWidget.boxSize == widget.boxSize) {
      return;
    }

    _thumbnailNotifier.value = null;
    _loadData();
  }

  void _loadData() {
    _cancelSharp();
    final asset = widget.mediaItem.asset;
    final box = widget.boxSize;
    final cached = cachedCardThumbnail(context, asset, box);
    if (cached != null) {
      _thumbnailNotifier.value = cached;
      _loadSharp(asset, box);
      return;
    }
    loadCardThumbnail(context, asset, box).then((data) {
      if (!mounted || widget.mediaItem.asset.id != asset.id) return;
      if (data != null) _thumbnailNotifier.value = data;
      _loadSharp(asset, box);
    });
  }

  void _loadSharp(AssetEntity asset, Size box) {
    if (_sharpCancel != null || box != widget.boxSize) return;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cancel = Completer<void>();
    _sharpCancel = cancel;
    ThumbnailMemoryCache.instance
        .loadSharp(
          asset,
          (box.width * dpr).round(),
          (box.height * dpr).round(),
          sharpThumbnailLoader,
          cancel.future,
        )
        .then((data) {
          if (data == null || cancel.isCompleted || !mounted) return;
          _thumbnailNotifier.value = data;
        });
  }

  void _cancelSharp() {
    final cancel = _sharpCancel;
    if (cancel != null && !cancel.isCompleted) cancel.complete();
    _sharpCancel = null;
  }

  void _showInfoSheet() {
    final item = widget.mediaItem;
    final fileSizeFuture = item.fileSizeAsync;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.separator,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            _InfoRow(icon: Icons.title, label: context.l10n.infoName, value: item.title ?? context.l10n.unknownTitle),
            _InfoRow(
              icon: Icons.calendar_today,
              label: context.l10n.infoDate,
              value: item.createDate == null
                  ? context.l10n.unknownDate
                  : DateFormat.yMd().format(item.createDate!),
            ),
            FutureBuilder<int>(
              future: fileSizeFuture,
              builder: (_, snapshot) => _InfoRow(
                icon: Icons.storage,
                label: context.l10n.infoSize,
                value: snapshot.hasData && snapshot.data! > 0
                    ? MediaItem.formatSize(snapshot.data!)
                    : context.l10n.infoCalculating,
              ),
            ),
            _InfoRow(
              icon: Icons.aspect_ratio,
              label: context.l10n.infoDimensions,
              value: item.dimensions,
            ),
            if (item.isVideo)
              _InfoRow(
                icon: Icons.timer,
                label: context.l10n.infoDuration,
                value: item.formattedDuration,
              ),
            if (item.isLivePhoto)
              _InfoRow(
                icon: Icons.motion_photos_on,
                label: context.l10n.infoType,
                value: 'Live Photo',
              ),
          ],
        ),
      ),
    );
  }

  String get _heroTag => 'media_zoom_${widget.mediaItem.asset.id}';

  Future<void> _openZoom() async {
    if (widget.mediaItem.isVideo || widget.mediaItem.isLivePhoto) return;

    final imageData = _thumbnailNotifier.value;
    if (imageData == null || !mounted) return;

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final closed = Completer<void>();
    final fullResLoader = zoomImageData(
      widget.mediaItem.asset,
      ThumbnailSize(
        (widget.boxSize.width * dpr * mediaZoomScale).round(),
        (widget.boxSize.height * dpr * mediaZoomScale).round(),
      ),
      cancelled: closed.future,
    );

    await Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        pageBuilder: (_, __, ___) => MediaZoomPage(
          imageData: imageData,
          heroTag: _heroTag,
          fullResLoader: fullResLoader,
        ),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 250),
      ),
    );
    closed.complete();
  }

  Future<void> _shareMedia() async {
    if (_isSharingNotifier.value) return;

    final box =
        _shareButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box != null
        ? box.localToGlobal(Offset.zero) & box.size
        : null;

    _isSharingNotifier.value = true;

    try {
      final item = widget.mediaItem;
      final file = await item.asset.loadFile(withSubtype: item.isLivePhoto);

      if (file == null || !mounted) {
        _isSharingNotifier.value = false;
        return;
      }

      await Share.shareXFiles([XFile(file.path)], sharePositionOrigin: origin);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.shareError('$e'))));
      }
    }

    if (mounted) _isSharingNotifier.value = false;
  }

  @override
  void dispose() {
    _cancelSharp();
    _thumbnailNotifier.dispose();
    _isSharingNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTap: _openZoom,
      child: Container(
        color: AppColors.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ValueListenableBuilder<Uint8List?>(
              valueListenable: _thumbnailNotifier,
              builder: (context, thumbnail, _) {
                if (widget.mediaItem.isLivePhoto) {
                  return LivePhotoPreview(
                    key: _livePhotoKey,
                    mediaItem: widget.mediaItem,
                    thumbnail: thumbnail,
                    isFrontCard: widget.isFrontCard,
                  );
                }
                if (widget.mediaItem.isVideo) {
                  return VideoPreview(
                    key: _videoKey,
                    mediaItem: widget.mediaItem,
                    boxSize: widget.boxSize,
                    thumbnail: thumbnail,
                    isFrontCard: widget.isFrontCard,
                  );
                }

                if (thumbnail != null) {
                  final physicalWidth =
                      (MediaQuery.sizeOf(context).width *
                              MediaQuery.devicePixelRatioOf(context))
                          .toInt();
                  return Hero(
                    tag: _heroTag,
                    child: SizedBox.expand(
                      child: Image.memory(
                        thumbnail,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        cacheWidth: physicalWidth,
                      ),
                    ),
                  );
                }
                return const ThumbnailPlaceholder();
              },
            ),
            Positioned(
              bottom: 12,
              right: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.onFavorite != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _CircleButton(
                        icon: widget.isFavorited
                            ? Icons.star
                            : Icons.star_outline,
                        onTap: widget.onFavorite!,
                        color: widget.isFavorited
                            ? AppColors.primaryLight
                            : AppColors.surface,
                        size: 24,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _CircleButton(
                      icon: Icons.info_outline,
                      onTap: _showInfoSheet,
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: _isSharingNotifier,
                    builder: (context, isSharing, _) {
                      if (isSharing) {
                        return Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.textPrimary.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                          child: const SizedBox(
                            width: 20,
                            height: 20,
                            child: GradientProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      }
                      return _CircleButton(
                        key: _shareButtonKey,
                        icon: Icons.share,
                        onTap: _shareMedia,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final double size;

  const _CircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color = AppColors.surface,
    this.size = 20,
  });

  @override
  State<_CircleButton> createState() => _CircleButtonState();
}

class _CircleButtonState extends State<_CircleButton> {
  Offset? _downPosition;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) => _downPosition = event.position,
      onPointerUp: (event) {
        if (_downPosition != null &&
            (event.position - _downPosition!).distance < 20) {
          widget.onTap();
        }
        _downPosition = null;
      },
      onPointerCancel: (_) => _downPosition = null,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.textPrimary.withValues(alpha: 0.5),
          shape: BoxShape.circle,
        ),
        child: Icon(widget.icon, color: widget.color, size: widget.size),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: AppColors.textSecondary, size: 18),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class ThumbnailPlaceholder extends StatefulWidget {
  const ThumbnailPlaceholder({super.key});

  @override
  State<ThumbnailPlaceholder> createState() => _ThumbnailPlaceholderState();
}

class _ThumbnailPlaceholderState extends State<ThumbnailPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          color: AppColors.placeholder,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ShaderMask(
                shaderCallback: (bounds) {
                  return LinearGradient(
                    begin: Alignment(-1.0 + 2.0 * _controller.value, 0),
                    end: Alignment(-0.5 + 2.0 * _controller.value, 0),
                    colors: [
                      AppColors.surface.withValues(alpha: 0),
                      AppColors.surface.withValues(alpha: 0.6),
                      AppColors.surface.withValues(alpha: 0),
                    ],
                  ).createShader(bounds);
                },
                blendMode: BlendMode.srcATop,
                child: Container(color: AppColors.placeholder),
              ),
              child!,
            ],
          ),
        );
      },
      child: Center(
        child: Icon(
          Icons.image_outlined,
          size: 48,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
