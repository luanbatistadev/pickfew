import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n_extension.dart';
import '../services/category_scanner.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'asset_thumbnail.dart';
import 'gradient_progress_indicator.dart';

const streamingVideoViewType = 'pickfew/video';

enum StreamingStatus { loading, ready, failed }

typedef StreamingState = ({
  StreamingStatus status,
  double? progress,
  int position,
  int duration,
  bool playing,
});

const StreamingState _initialState = (
  status: StreamingStatus.loading,
  progress: null,
  position: 0,
  duration: 0,
  playing: false,
);

class StreamingVideoPlayer extends StatefulWidget {
  const StreamingVideoPlayer({super.key, required this.entry});

  final SizedMedia entry;

  @override
  State<StreamingVideoPlayer> createState() => _StreamingVideoPlayerState();
}

class _StreamingVideoPlayerState extends State<StreamingVideoPlayer> {
  final _state = ValueNotifier(_initialState);
  MethodChannel? _channel;
  var _attempt = 0;
  var _scrubbing = false;

  @override
  void dispose() {
    _release();
    _state.dispose();
    super.dispose();
  }

  void _created(int viewId) {
    if (!mounted) return;
    _channel = MethodChannel('$streamingVideoViewType/$viewId')
      ..setMethodCallHandler(_onEvent);
  }

  Future<void> _onEvent(MethodCall call) async {
    if (!mounted) return;
    final args = call.arguments as Map? ?? const {};
    final current = _state.value;
    switch (call.method) {
      case 'state':
        _state.value = switch (args['status']) {
          'ready' => (
            status: StreamingStatus.ready,
            progress: null,
            position: current.position,
            duration: (args['duration'] as num?)?.toInt() ?? 0,
            playing: true,
          ),
          'error' => (
            status: StreamingStatus.failed,
            progress: null,
            position: 0,
            duration: 0,
            playing: false,
          ),
          _ => (
            status: StreamingStatus.loading,
            progress: (args['progress'] as num?)?.toDouble(),
            position: 0,
            duration: 0,
            playing: false,
          ),
        };
      case 'position':
        if (_scrubbing) return;
        _state.value = (
          status: current.status,
          progress: current.progress,
          position: (args['position'] as num?)?.toInt() ?? current.position,
          duration: current.duration,
          playing: args['playing'] == true,
        );
    }
  }

  Future<void> _send(String method, [Object? arguments]) async {
    try {
      await _channel?.invokeMethod<void>(method, arguments);
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  void _release() {
    final channel = _channel;
    if (channel == null) return;
    channel.setMethodCallHandler(null);
    _send('dispose');
    _channel = null;
  }

  void _retry() {
    _release();
    _state.value = _initialState;
    setState(() => _attempt++);
  }

  void _togglePlay() {
    if (_state.value.playing) {
      _send('pause');
      return;
    }
    _send('play');
  }

  void _scrub(double millis) {
    _scrubbing = true;
    final current = _state.value;
    _state.value = (
      status: current.status,
      progress: current.progress,
      position: millis.round(),
      duration: current.duration,
      playing: current.playing,
    );
  }

  void _seek(double millis) {
    _scrub(millis);
    _scrubbing = false;
    _send('seek', millis.round());
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        UiKitView(
          key: ValueKey(_attempt),
          viewType: streamingVideoViewType,
          creationParams: {
            'id': widget.entry.item.asset.id,
            'allowNetwork': true,
          },
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: _created,
        ),
        ValueListenableBuilder<StreamingState>(
          valueListenable: _state,
          builder: (context, state, _) => state.status == StreamingStatus.ready
              ? StreamingVideoControls(
                  state: state,
                  onTogglePlay: _togglePlay,
                  onScrub: _scrub,
                  onSeek: _seek,
                )
              : VideoLoadingOverlay(
                  entry: widget.entry,
                  failed: state.status == StreamingStatus.failed,
                  progress: state.progress,
                  onRetry: _retry,
                ),
        ),
      ],
    );
  }
}

class StreamingVideoControls extends StatelessWidget {
  const StreamingVideoControls({
    super.key,
    required this.state,
    required this.onTogglePlay,
    required this.onScrub,
    required this.onSeek,
  });

  final StreamingState state;
  final VoidCallback onTogglePlay;
  final ValueChanged<double> onScrub;
  final ValueChanged<double> onSeek;

  @override
  Widget build(BuildContext context) {
    final duration = max(state.duration, 1).toDouble();
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTogglePlay,
          child: state.playing
              ? const SizedBox.expand()
              : const Center(child: PlayBadge()),
        ),
        Positioned(
          left: 8,
          right: 8,
          bottom: 0,
          child: Slider(
            value: state.position.clamp(0, duration).toDouble(),
            max: duration,
            activeColor: AppColors.primary,
            inactiveColor: AppColors.surface.withValues(alpha: 0.3),
            onChanged: onScrub,
            onChangeEnd: onSeek,
          ),
        ),
      ],
    );
  }
}

class PlayBadge extends StatelessWidget {
  const PlayBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.textPrimary.withValues(alpha: 0.6),
        shape: BoxShape.circle,
      ),
      child: const Padding(
        padding: EdgeInsets.all(16),
        child: Icon(Icons.play_arrow, color: AppColors.surface, size: 40),
      ),
    );
  }
}

class VideoLoadingOverlay extends StatelessWidget {
  const VideoLoadingOverlay({
    super.key,
    required this.entry,
    required this.failed,
    required this.onRetry,
    this.progress,
  });

  final SizedMedia entry;
  final bool failed;
  final double? progress;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textStyle = AppTextStyles.body.copyWith(color: AppColors.surface);
    return Stack(
      fit: StackFit.expand,
      children: [
        AssetThumbnail(asset: entry.item.asset, fit: BoxFit.contain),
        ColoredBox(color: AppColors.textPrimary.withValues(alpha: 0.4)),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: failed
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
                      style: textStyle,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: onRetry,
                      child: Text(context.l10n.retry),
                    ),
                  ]
                : [
                    GradientProgressIndicator(value: progress),
                    if (progress != null || entry.cloudBytes > 0) ...[
                      const SizedBox(height: 12),
                      Text(context.l10n.loadingFromICloud, style: textStyle),
                    ],
                  ],
          ),
        ),
      ],
    );
  }
}
