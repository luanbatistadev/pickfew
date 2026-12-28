import 'package:flutter/material.dart';

import '../../l10n/l10n_extension.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

class HomeTip extends StatelessWidget {
  const HomeTip({super.key, required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.caption.copyWith(color: AppColors.surface);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.textPrimary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Row(
          children: [
            Expanded(child: Text(context.l10n.homeTip, style: style)),
            TextButton(
              onPressed: onDismiss,
              child: Text(context.l10n.homeTipOk, style: style),
            ),
          ],
        ),
      ),
    );
  }
}
