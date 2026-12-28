import 'package:flutter/material.dart';

import '../../theme/app_text_styles.dart';

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
      child: Text(text, style: AppTextStyles.title),
    );
  }
}
