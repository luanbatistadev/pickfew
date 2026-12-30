import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pickfew/theme/app_colors.dart';
import 'package:pickfew/theme/app_theme.dart';

void main() {
  test('buildAppTheme is light and orange', () {
    final theme = buildAppTheme(platform: TargetPlatform.iOS);

    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, AppColors.primary);
    expect(theme.scaffoldBackgroundColor, AppColors.background);
  });

  test('buildAppTheme uses the iOS system family on iOS', () {
    final theme = buildAppTheme(platform: TargetPlatform.iOS);
    final expected = Typography.material2021(platform: TargetPlatform.iOS)
        .black
        .bodyMedium!
        .fontFamily;

    expect(theme.textTheme.bodyMedium!.fontFamily, expected);
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    test('no serif family on $platform', () {
      final theme = buildAppTheme(platform: platform);
      final families = [
        theme.textTheme.displayLarge,
        theme.textTheme.headlineMedium,
        theme.textTheme.titleMedium,
        theme.textTheme.bodyLarge,
        theme.textTheme.bodyMedium,
        theme.textTheme.labelSmall,
      ].map((style) => (style!.fontFamily ?? '').toLowerCase());

      for (final family in families) {
        expect(family, isNot(contains('serif')));
        expect(family, isNot(contains('georgia')));
        expect(family, isNot(contains('playfair')));
      }
    });
  }
}
