import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swipe/screens/splash_screen.dart';

void main() {
  testWidgets('navigates to next after the animation', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SplashScreen(next: (_) => const Text('home'))));
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('skips the animation when animations are disabled', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(MaterialApp(home: SplashScreen(next: (_) => const Text('home'))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('shows the Pickfew wordmark', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SplashScreen(next: (_) => const Text('home'))));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('Pickfew'), findsOneWidget);
    await tester.pumpAndSettle();
  });
}
