import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../l10n/l10n_extension.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../asset_thumbnail.dart';

List<List<AssetEntity>> groupByYear(List<AssetEntity> assets) {
  final byYear = <int, List<AssetEntity>>{};
  for (final asset in assets) {
    byYear.putIfAbsent(asset.createDateTime.year, () => []).add(asset);
  }
  final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final year in years)
      byYear[year]!
        ..sort((a, b) => a.createDateTime.compareTo(b.createDateTime)),
  ];
}

class OnThisDayStrip extends StatelessWidget {
  const OnThisDayStrip({super.key, required this.assets, required this.onOpen});

  final List<AssetEntity> assets;
  final ValueChanged<List<AssetEntity>> onOpen;

  @override
  Widget build(BuildContext context) {
    final years = groupByYear(assets);
    final shadows = [
      Shadow(
        color: AppColors.textPrimary.withValues(alpha: 0.5),
        blurRadius: 3,
        offset: const Offset(0, 1),
      ),
    ];
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: years.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => GestureDetector(
          onTap: () => onOpen(years[index]),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 92,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AssetThumbnail(asset: years[index].first),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 7,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${years[index].first.createDateTime.year}',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.surface,
                            fontWeight: FontWeight.w700,
                            shadows: shadows,
                          ),
                        ),
                        Text(
                          context.l10n.onThisDayItems(years[index].length),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.surface,
                            fontSize: 11,
                            shadows: shadows,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
