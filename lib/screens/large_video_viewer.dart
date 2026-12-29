import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/category_scanner.dart';
import '../services/device_info_channel.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/asset_thumbnail.dart';
import '../widgets/gradient_progress_indicator.dart';

class LargeVideoViewer extends StatefulWidget {
  const LargeVideoViewer({
    super.key,
    required this.items,
    required this.initialId,
    required this.onDelete,
    required this.onKeep,
  });

  final ValueListenable<List<SizedMedia>?> items;
  final String initialId;
  final Future<void> Function(SizedMedia entry) onDelete;
  final Future<void> Function(SizedMedia entry) onKeep;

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
                      child: Text(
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
                    itemBuilder: (context, index) => index == page
                        ? LargeVideoPlayer(
                            key: ValueKey(items[index].item.asset.id),
                            entry: items[index],
                          )
                        : AssetThumbnail(
                            asset: items[index].item.asset,
                            fit: BoxFit.contain,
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
  final _device = DeviceInfoChannel();
  final _status = ValueNotifier(_PlayerStatus.loading);
  VideoPlayerController? _controller;
  bool _disposed = false;

  String get _id => widget.entry.item.asset.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_status.value == _PlayerStatus.loading && _controller == null) {
      _device.cancelPlayableVideo(_id);
    }
    _controller?.dispose();
    _status.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _status.value = _PlayerStatus.loading;
    try {
      final url = await _device.playableVideoUrl(_id);
      if (_disposed || url == null) return;
      final uri = Uri.parse(url);
      final controller = _controller = uri.isScheme('file')
          ? VideoPlayerController.file(File(uri.toFilePath()))
          : VideoPlayerController.networkUrl(uri);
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
        return Stack(
          fit: StackFit.expand,
          children: [
            AssetThumbnail(
              asset: widget.entry.item.asset,
              fit: BoxFit.contain,
            ),
            ColoredBox(color: AppColors.textPrimary.withValues(alpha: 0.4)),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: status == _PlayerStatus.failed
                    ? [
                        const Icon(
                          Icons.cloud_off,
                          color: AppColors.surface,
                          size: 40,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.l10n.videoLoadFailed,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.surface,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _load,
                          child: Text(context.l10n.retry),
                        ),
                      ]
                    : [
                        const GradientProgressIndicator(),
                        if (widget.entry.cloudBytes > 0) ...[
                          const SizedBox(height: 12),
                          Text(
                            context.l10n.loadingFromICloud,
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.surface,
                            ),
                          ),
                        ],
                      ],
              ),
            ),
          ],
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
              : IgnorePointer(
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.textPrimary.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(16),
                        child: Icon(
                          Icons.play_arrow,
                          color: AppColors.surface,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
                ),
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
