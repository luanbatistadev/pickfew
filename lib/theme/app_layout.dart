import 'dart:math';

import 'package:flutter/widgets.dart';

class AppLayout {
  static const tabletBreakpoint = 600.0;
  static const readableWidth = 640.0;
  static const tabletPaywallWidth = 560.0;
  static const tabletPaywallHeight = 720.0;
  static const windowControlsInset = 44.0;

  static bool isTablet(BuildContext context) =>
      MediaQuery.sizeOf(context).shortestSide >= tabletBreakpoint;

  static double sideInset(BuildContext context, double base) =>
      max(base, (MediaQuery.sizeOf(context).width - readableWidth) / 2);

  static Widget clearWindowControls(BuildContext context, Widget child) {
    if (!isTablet(context)) return child;
    final media = MediaQuery.of(context);
    if (media.padding.top >= windowControlsInset) return child;
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(top: windowControlsInset),
        viewPadding: media.viewPadding.copyWith(top: windowControlsInset),
      ),
      child: child,
    );
  }
}
