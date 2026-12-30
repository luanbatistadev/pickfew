import 'package:flutter/material.dart';

import '../../l10n/l10n_extension.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const SizedBox(
                width: 44,
                height: 44,
                child: Stack(
                  children: [
                    MiniCard(left: 4, top: 8, opacity: 0.35),
                    MiniCard(left: 9, top: 5, opacity: 0.6),
                    MiniCard(left: 15, top: 2, opacity: 1, turns: 12 / 360),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.homeReviewTitle,
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      context.l10n.homeReviewSubtitle,
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.other),
            ],
          ),
        ),
      ),
    );
  }
}

class MiniCard extends StatelessWidget {
  const MiniCard({
    super.key,
    required this.left,
    required this.top,
    required this.opacity,
    this.turns = 0,
  });

  final double left;
  final double top;
  final double opacity;
  final double turns;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      top: top,
      child: RotationTransition(
        turns: AlwaysStoppedAnimation(turns),
        child: Container(
          width: 26,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: opacity),
            borderRadius: BorderRadius.circular(7),
          ),
        ),
      ),
    );
  }
}
