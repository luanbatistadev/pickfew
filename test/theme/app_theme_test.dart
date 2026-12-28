import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swipe/theme/app_colors.dart';
import 'package:swipe/theme/app_theme.dart';

void main() {
  test('buildAppTheme is light and orange', () {
    final theme = buildAppTheme();

    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, AppColors.primary);
    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(theme.textTheme.bodyMedium!.fontFamily, isNull);
  });
}
