import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/category_scanner.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/asset_thumbnail.dart';
import '../widgets/image_viewer.dart';
import '../widgets/streaming_video_player.dart';

class LargeVideoViewer extends StatefulWidget {
  const LargeVideoViewer({
    super.key,
    required this.items,
    required this.initialId,
    required this.onDelete,
    required this.onKeep,
    this.header,
  });

  final ValueListenable<List<SizedMedia>?> items;
  final String initialId;
  final Future<void> Function(SizedMedia entry) onDelete;
  final Future<void> Function(SizedMedia entry) onKeep;
  final Widget Function(BuildContext context, int page, List<SizedMedia> items)?
  header;

  @override
  State<LargeVideoViewer> createState() => _LargeVideoViewerState();
}

class _LargeVideoViewerState extends State<LargeVideoViewer> {
  late final PageController _pages;
  late final ValueNotifier<int> _page;
  final _isBusy = ValueNotifier(false);
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    final items = widget.items.value ?? const [];
    final index = items.indexWhere((e) => e.item.asset.id == widget.initialId);
    _page = ValueNotifier(index < 0 ? 0 : index);
    _pages = PageController(initialPage: _page.value);
  }

  @override
  void dispose() {
    _pages.dispose();
    _page.dispose();
    _isBusy.dispose();
    super.dispose();
  }

  Future<void> _act(
    Future<void> Function(SizedMedia entry) action,
    SizedMedia entry,
  ) async {
    if (_isBusy.value) return;
    _isBusy.value = true;
    try {
      await action(entry);
    } finally {
      if (mounted) _isBusy.value = false;
    }
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.textPrimary,
      body: ListenableBuilder(
        listenable: Listenable.merge([widget.items, _page]),
        builder: (context, _) {
          final items = widget.items.value ?? const <SizedMedia>[];
          if (items.isEmpty) {
            _close();
            return const SizedBox.shrink();
          }
          final page = _page.value.clamp(0, items.length - 1);
          final current = items[page];
          return SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    const CloseButton(color: AppColors.surface),
                    Expanded(
                      child:
                          widget.header?.call(context, page, items) ??
                          Text(
                            '${current.item.formattedDuration} · '
                            '${MediaItem.formatSize(current.bytes + current.cloudBytes)}',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.title.copyWith(
                              color: AppColors.surface,
                            ),
                          ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: items.length,
                    onPageChanged: (index) => _page.value = index,
                    itemBuilder: (context, index) => index != page
                        ? AssetThumbnail(
                            asset: items[index].item.asset,
                            fit: BoxFit.contain,
                          )
                        : !items[index].item.isVideo
                        ? FullImagePage(
                            key: ValueKey(items[index].item.asset.id),
                            item: items[index].item,
                          )
                        : defaultTargetPlatform == TargetPlatform.iOS
                        ? StreamingVideoPlayer(
                            key: ValueKey(items[index].item.asset.id),
                            entry: items[index],
                          )
                        : LargeVideoPlayer(
                            key: ValueKey(items[index].item.asset.id),
                            entry: items[index],
                          ),
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: _isBusy,
                  builder: (context, busy, _) => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: busy
                                ? null
                                : () => _act(widget.onDelete, current),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.danger,
                              minimumSize: const Size.fromHeight(52),
                            ),
                            child: Text(context.l10n.delete),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: busy
                                ? null
                                : () => _act(widget.onKeep, current),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.surface,
                              foregroundColor: AppColors.textPrimary,
                              minimumSize: const Size.fromHeight(52),
                            ),
                            child: Text(context.l10n.keep),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

enum _PlayerStatus { loading, ready, failed }

class LargeVideoPlayer extends StatefulWidget {
  const LargeVideoPlayer({super.key, required this.entry});

  final SizedMedia entry;

  @override
  State<LargeVideoPlayer> createState() => _LargeVideoPlayerState();
}

class _LargeVideoPlayerState extends State<LargeVideoPlayer> {
  final _status = ValueNotifier(_PlayerStatus.loading);
  VideoPlayerController? _controller;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _disposed = true;
    _controller?.dispose();
    _status.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _status.value = _PlayerStatus.loading;
    try {
      final url = await widget.entry.item.asset.getMediaUrl();
      if (_disposed) return;
      if (url == null) throw StateError('no media url');
      final uri = Uri.parse(url);
      final controller = _controller = uri.isScheme('content')
          ? VideoPlayerController.contentUri(uri)
          : VideoPlayerController.file(File(uri.toFilePath()));
      await controller.initialize();
      if (_disposed) return;
      await controller.play();
      if (_disposed) return;
      _status.value = _PlayerStatus.ready;
    } catch (_) {
      if (_disposed) return;
      await _controller?.dispose();
      _controller = null;
      _status.value = _PlayerStatus.failed;
    }
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null) return;
    controller.value.isPlaying ? controller.pause() : controller.play();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_PlayerStatus>(
      valueListenable: _status,
      builder: (context, status, _) {
        final controller = _controller;
        if (status == _PlayerStatus.ready && controller != null) {
          return LargeVideoControls(
            controller: controller,
            onTogglePlay: _togglePlay,
          );
        }
        return VideoLoadingOverlay(
          entry: widget.entry,
          failed: status == _PlayerStatus.failed,
          onRetry: _load,
        );
      },
    );
  }
}

class LargeVideoControls extends StatelessWidget {
  const LargeVideoControls({
    super.key,
    required this.controller,
    required this.onTogglePlay,
  });

  final VideoPlayerController controller;
  final VoidCallback onTogglePlay;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTogglePlay,
          child: Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
        ),
        ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: controller,
          builder: (context, value, _) => value.isPlaying
              ? const SizedBox.shrink()
              : const IgnorePointer(child: Center(child: PlayBadge())),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 8,
          child: VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
            colors: VideoProgressColors(
              playedColor: AppColors.primary,
              bufferedColor: AppColors.surface.withValues(alpha: 0.5),
              backgroundColor: AppColors.surface.withValues(alpha: 0.2),
            ),
          ),
        ),
      ],
    );
  }
}
