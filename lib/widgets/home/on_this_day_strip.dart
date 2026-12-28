import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../asset_thumbnail.dart';

class OnThisDayStrip extends StatelessWidget {
  const OnThisDayStrip({super.key, required this.assets});

  final List<AssetEntity> assets;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: assets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 92,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AssetThumbnail(asset: assets[index]),
                Positioned(
                  left: 8,
                  bottom: 7,
                  child: Text(
                    '${assets[index].createDateTime.year}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.surface,
                      fontWeight: FontWeight.w700,
                      shadows: [
                        Shadow(
                          color: AppColors.textPrimary.withValues(alpha: 0.5),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
