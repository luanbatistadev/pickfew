import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n_extension.dart';
import '../../models/media_item.dart';
import '../../services/category_scanner.dart';
import '../../services/device_info_channel.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_layout.dart';
import '../../theme/app_text_styles.dart';
import 'skeleton_pulse.dart';

const _minSegmentWidth = 3.0;

String formatStorageGb(int bytes) => '${(bytes / 1e9).round()} GB';

class StorageCard extends StatelessWidget {
  const StorageCard({
    super.key,
    required this.storage,
    required this.photoBytes,
    required this.videoBytes,
    required this.freeableBytes,
    this.freeableCloudBytes = 0,
    this.freeableKnown = true,
    this.scanProgress,
  });

  final DeviceStorage storage;
  final int photoBytes;
  final int videoBytes;
  final int freeableBytes;
  final int freeableCloudBytes;
  final bool freeableKnown;
  final ScanProgress? scanProgress;

  @override
  Widget build(BuildContext context) {
    final used = storage.usedBytes;
    final total = math.max(storage.totalBytes, 1);
    final photos = math.min(photoBytes, used);
    final videos = math.min(videoBytes, used - photos);
    final other = math.max(used - photos - videos, 0);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              defaultTargetPlatform == TargetPlatform.iOS
                  ? (AppLayout.isTablet(context) ? 'iPad' : 'iPhone')
                  : context.l10n.homeDevicePhone,
              style: AppTextStyles.caption,
            ),
            if (storage.totalBytes <= 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  context.l10n.homeStorageUnavailable,
                  style: AppTextStyles.title,
                ),
              )
            else
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 5,
                children: [
                  Text(formatStorageGb(used), style: AppTextStyles.number),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      context.l10n.homeStorageOf(
                        formatStorageGb(storage.totalBytes),
                      ),
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 10,
                  child: ColoredBox(
                    color: AppColors.separator,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        double segment(int bytes) => bytes <= 0
                            ? 0
                            : math.max(_minSegmentWidth, width * bytes / total);
                        final photoWidth = segment(photos);
                        final videoWidth = segment(videos);
                        final otherWidth = math.min(
                          segment(other),
                          math.max(width - photoWidth - videoWidth, 0.0),
                        );
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (segmentWidth, color) in [
                              (photoWidth, AppColors.primary),
                              (videoWidth, AppColors.videos),
                              (otherWidth, AppColors.other),
                            ])
                              SizedBox(
                                width: segmentWidth,
                                child: ColoredBox(color: color),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                StorageLegend(
                  color: AppColors.primary,
                  label: context.l10n.homeLegendPhotos,
                ),
                StorageLegend(
                  color: AppColors.videos,
                  label: context.l10n.homeLegendVideos,
                ),
                StorageLegend(
                  color: AppColors.other,
                  label: context.l10n.homeLegendOther,
                ),
              ],
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: scanProgress != null
                    ? ScanProgressLine(progress: scanProgress!)
                    : Row(
                        children: [
                          Text(
                            context.l10n.homeFreeable,
                            style: AppTextStyles.body.copyWith(fontSize: 13),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: freeableKnown
                                ? Text(
                                    freeableCloudBytes <= 0
                                        ? MediaItem.formatSize(freeableBytes)
                                        : freeableBytes <= 0
                                        ? context.l10n.homeFreeableCloudOnly(
                                            MediaItem.formatSize(
                                              freeableCloudBytes,
                                            ),
                                          )
                                        : context.l10n.homeFreeableSplit(
                                            MediaItem.formatSize(freeableBytes),
                                            MediaItem.formatSize(
                                              freeableCloudBytes,
                                            ),
                                          ),
                                    textAlign: TextAlign.end,
                                    style: AppTextStyles.body.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                : Align(
                                    alignment: Alignment.centerRight,
                                    child: SkeletonPulse(
                                      child: Container(
                                        key: const Key('freeable-skeleton'),
                                        width: 72,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: AppColors.placeholder,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ScanProgressLine extends StatelessWidget {
  const ScanProgressLine({super.key, required this.progress});

  final ScanProgress progress;

  @override
  Widget build(BuildContext context) {
    final fraction = progress.total > 0
        ? (progress.done / progress.total).clamp(0.0, 1.0)
        : null;
    final label = progress.paused
        ? context.l10n.homeScanPaused
        : fraction == null
        ? context.l10n.homeScanGallery
        : context.l10n.homeScanGalleryCount(progress.done, progress.total);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.body.copyWith(fontSize: 13)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: progress.paused ? fraction ?? 0 : fraction,
            minHeight: 3,
            color: AppColors.primary,
            backgroundColor: AppColors.surface,
          ),
        ),
      ],
    );
  }
}

class StorageLegend extends StatelessWidget {
  const StorageLegend({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(
            fontSize: 11,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class LiveScanProgressLine extends StatelessWidget {
  const LiveScanProgressLine({super.key, required this.progress});

  final ValueListenable<ScanProgress?> progress;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: progress,
      builder: (context, value, _) => value == null
          ? const SizedBox.shrink()
          : ScanProgressLine(progress: value),
    );
  }
}
