import 'package:flutter/material.dart';

import '../../l10n/l10n_extension.dart';
import '../../services/category_summary.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import 'category_tile.dart';

class CleanCategoryList extends StatelessWidget {
  const CleanCategoryList({super.key, required this.ids});

  final List<CategoryId> ids;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (var i = 0; i < ids.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 0.5,
                thickness: 0.5,
                color: AppColors.separator,
              ),
            CategoryRow(id: ids[i]),
          ],
        ],
      ),
    );
  }
}

class CategoryRow extends StatelessWidget {
  const CategoryRow({super.key, required this.id});

  final CategoryId id;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.success,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.check, color: AppColors.surface, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(categoryName(context, id), style: AppTextStyles.body),
          ),
          Text(
            context.l10n.homeAllClean,
            style: AppTextStyles.caption.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.success,
            ),
          ),
        ],
      ),
    );
  }
}
