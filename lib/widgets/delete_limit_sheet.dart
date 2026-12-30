import 'package:flutter/material.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../screens/paywall_screen.dart';
import '../services/analytics.dart';
import '../services/delete_quota.dart';
import '../services/media_service.dart';
import '../store/pro_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

Future<Set<String>> deleteWithinLimit(
  BuildContext context,
  List<String> ids, {
  required int bytes,
  required DeleteCategory category,
  DeleteQuota quota = const DeleteQuota(),
}) async {
  if (ids.isEmpty) return {};
  final pro = ProStore().isPro;
  var allowed = ids;
  if (!pro.value) {
    final left = await quota.remaining();
    if (ids.length > left) {
      Analytics.limitHit(selected: ids.length, left: left);
      if (!context.mounted) return {};
      final unlocked = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) =>
            DeleteLimitSheet(count: ids.length, bytes: bytes, left: left),
      );
      if (unlocked == null) return {};
      allowed = pro.value ? ids : ids.take(left).toList();
      if (allowed.isEmpty) return {};
    }
  }
  final deleted = (await MediaService().deleteReturningIds(allowed)).toSet();
  if (!pro.value) await quota.record(deleted.length);
  if (deleted.isNotEmpty) {
    Analytics.deleteDone(
      category: category,
      count: deleted.length,
      bytes: bytes * deleted.length ~/ ids.length,
    );
  }
  return deleted;
}

class DeleteLimitSheet extends StatelessWidget {
  const DeleteLimitSheet({
    super.key,
    required this.count,
    required this.bytes,
    required this.left,
  });

  final int count;
  final int bytes;
  final int left;

  Future<void> _unlock(BuildContext context) async {
    final unlocked = await showPaywall(context, source: PaywallSource.limit);
    if (unlocked && context.mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = l10n.limitItems(count);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primaryLight, AppColors.primaryDark],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const SizedBox.square(
                dimension: 52,
                child: Icon(Icons.check, color: AppColors.surface, size: 28),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.limitTitle,
              style: AppTextStyles.title.copyWith(fontSize: 19),
            ),
            const SizedBox(height: 4),
            Text(
              bytes > 0 ? '$items · ${MediaItem.formatSize(bytes)}' : items,
              textAlign: TextAlign.center,
              style: AppTextStyles.number.copyWith(
                fontSize: 30,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.limitBody(freeDeletesPerDay),
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: () => _unlock(context),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.limitUnlock,
                  style: AppTextStyles.title.copyWith(color: AppColors.surface),
                ),
              ),
            ),
            if (left > 0)
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  minimumSize: const Size(44, 44),
                ),
                child: Text(l10n.limitDeleteOnly(left)),
              ),
          ],
        ),
      ),
    );
  }
}
