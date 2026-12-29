import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../l10n/l10n_extension.dart';
import '../../models/media_item.dart';
import '../../services/category_summary.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../asset_thumbnail.dart';
import 'skeleton_pulse.dart';

enum TileShape { tall, square, wide }

const _gap = 10.0;

String categoryName(BuildContext context, CategoryId id) => switch (id) {
  CategoryId.duplicates => context.l10n.categoryDuplicates,
  CategoryId.blurry => context.l10n.categoryBlurry,
  CategoryId.screenshots => context.l10n.categoryScreenshots,
  CategoryId.largeVideos => context.l10n.largeVideosTitle,
};

class CategoryBento extends StatelessWidget {
  const CategoryBento({
    super.key,
    required this.ids,
    required this.summaries,
    required this.onOpen,
  });

  final List<CategoryId> ids;
  final Map<CategoryId, CategorySummary> summaries;
  final ValueChanged<CategoryId> onOpen;

  @override
  Widget build(BuildContext context) {
    final shapes = switch (ids.length) {
      1 => const [TileShape.wide],
      2 => const [TileShape.square, TileShape.square],
      3 => const [TileShape.tall, TileShape.square, TileShape.square],
      _ => const [
        TileShape.tall,
        TileShape.square,
        TileShape.square,
        TileShape.wide,
      ],
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final square = (constraints.maxWidth - _gap) / 2;
        final tiles = [
          for (var i = 0; i < shapes.length; i++)
            CategoryTile(
              id: ids[i],
              summary: summaries[ids[i]],
              shape: shapes[i],
              height: shapes[i] == TileShape.tall ? square * 2 + _gap : square,
              biggest: i == 0,
              onTap: () => onOpen(ids[i]),
            ),
        ];
        return _BentoGrid(tiles: tiles);
      },
    );
  }
}

class _BentoGrid extends StatelessWidget {
  const _BentoGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    if (tiles.length == 1) return tiles.first;
    if (tiles.length == 2) {
      return Row(
        children: [
          Expanded(child: tiles[0]),
          const SizedBox(width: _gap),
          Expanded(child: tiles[1]),
        ],
      );
    }
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: _gap),
            Expanded(
              child: Column(
                children: [
                  tiles[1],
                  const SizedBox(height: _gap),
                  tiles[2],
                ],
              ),
            ),
          ],
        ),
        if (tiles.length > 3) ...[const SizedBox(height: _gap), tiles[3]],
      ],
    );
  }
}

class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.id,
    required this.summary,
    required this.shape,
    required this.height,
    this.biggest = false,
    this.onTap,
  });

  final CategoryId id;
  final CategorySummary? summary;
  final TileShape shape;
  final double height;
  final bool biggest;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    final cover = summary?.coverAssetId;
    final loaded = summary != null;
    final textColor = loaded ? AppColors.surface : AppColors.textSecondary;

    return SizedBox(
      height: height,
      child: GestureDetector(
        onTap: loaded ? onTap : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (cover != null)
                AssetThumbnail(
                  asset: AssetEntity(
                    id: cover,
                    typeInt: id == CategoryId.largeVideos ? 2 : 1,
                    width: 0,
                    height: 0,
                  ),
                )
              else if (loaded)
                const ColoredBox(color: AppColors.placeholder)
              else
                const SkeletonPulse(
                  child: ColoredBox(color: AppColors.placeholder),
                ),
              if (loaded)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.4, 1],
                      colors: [
                        AppColors.textPrimary.withValues(alpha: 0),
                        AppColors.textPrimary.withValues(alpha: 0.55),
                      ],
                    ),
                  ),
                ),
              if (loaded && biggest && shape == TileShape.tall)
                Positioned(
                  top: 10,
                  left: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        context.l10n.homeMostSpace,
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      categoryName(context, id),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w700,
                        color: textColor,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (summary != null)
                      Text(
                        id == CategoryId.largeVideos
                            ? context.l10n.homeVideosSize(
                                summary.count,
                                MediaItem.formatSize(summary.totalBytes),
                              )
                            : context.l10n.homePhotosSize(
                                summary.count,
                                MediaItem.formatSize(summary.totalBytes),
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.surface.withValues(alpha: 0.92),
                        ),
                      )
                    else
                      Container(
                        width: 64,
                        height: 10,
                        margin: const EdgeInsets.only(top: 3),
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
