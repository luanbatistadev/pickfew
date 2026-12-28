import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/media_item.dart';
import '../theme/app_colors.dart';
import 'media_card.dart';

class LivePhotoPreview extends StatefulWidget {
  final MediaItem mediaItem;
  final Uint8List? thumbnail;
  final bool isFrontCard;

  const LivePhotoPreview({
    super.key,
    required this.mediaItem,
    this.thumbnail,
    this.isFrontCard = false,
  });

  @override
  LivePhotoPreviewState createState() => LivePhotoPreviewState();
}

class LivePhotoPreviewState extends State<LivePhotoPreview> {
  final _controllerNotifier = ValueNotifier<VideoPlayerController?>(null);
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    if (widget.isFrontCard) _loadVideo();
  }

  @override
  void didUpdateWidget(LivePhotoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaItem.asset.id != widget.mediaItem.asset.id) {
      _controllerNotifier.value?.dispose();
      _controllerNotifier.value = null;
      if (widget.isFrontCard) _loadVideo();
      return;
    }
    if (!oldWidget.isFrontCard && widget.isFrontCard) {
      _loadVideo();
    }
  }

  Future<void> _loadVideo() async {
    try {
      final isLocal = await widget.mediaItem.asset.isLocallyAvailable(
        withSubtype: true,
      );
      if (_disposed || !mounted || !isLocal) return;

      final File? videoFile = await widget.mediaItem.asset.loadFile(
        withSubtype: true,
      );
      if (_disposed || !mounted || videoFile == null) return;

      final controller = VideoPlayerController.file(videoFile);
      await controller.initialize();
      controller.setLooping(true);
      controller.setVolume(0);

      if (_disposed || !mounted) {
        controller.dispose();
        return;
      }

      _controllerNotifier.value = controller;
      controller.play();
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _controllerNotifier.value?.dispose();
    _controllerNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ValueListenableBuilder<VideoPlayerController?>(
          valueListenable: _controllerNotifier,
          builder: (context, controller, _) {
            if (controller != null && controller.value.isInitialized) {
              return FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: controller.value.size.width,
                  height: controller.value.size.height,
                  child: VideoPlayer(controller),
                ),
              );
            }
            if (widget.thumbnail != null) {
              final physicalWidth =
                  (MediaQuery.sizeOf(context).width *
                          MediaQuery.devicePixelRatioOf(context))
                      .toInt();
              return Image.memory(
                widget.thumbnail!,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                cacheWidth: physicalWidth,
              );
            }
            return const ThumbnailPlaceholder();
          },
        ),
        Positioned(
          top: 12,
          left: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.textPrimary.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.motion_photos_on,
                  color: AppColors.surface,
                  size: 14,
                ),
                SizedBox(width: 4),
                Text(
                  'LIVE',
                  style: TextStyle(
                    color: AppColors.surface,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
