import 'package:flutter/material.dart';

import '../../l10n/l10n_extension.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

class PermissionCard extends StatelessWidget {
  const PermissionCard({super.key, required this.denied, required this.onTap});

  final bool denied;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
            Text(context.l10n.permissionTitle, style: AppTextStyles.title),
            const SizedBox(height: 4),
            Text(
              denied
                  ? context.l10n.permissionDeniedBody
                  : context.l10n.permissionBody,
              style: AppTextStyles.body.copyWith(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(44),
                ),
                child: Text(
                  denied
                      ? context.l10n.permissionOpenSettings
                      : context.l10n.permissionAllow,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
