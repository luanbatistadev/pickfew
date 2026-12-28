import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

import '../l10n/l10n_extension.dart';
import '../theme/app_colors.dart';

class SplashScreen extends StatefulWidget {
  final WidgetBuilder next;

  const SplashScreen({super.key, required this.next});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _bloom;
  late final Animation<double> _backCards;
  late final Animation<double> _word;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
    _bloom = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 500 / 1100, curve: Curves.easeInOutCubic),
    );
    _backCards = CurvedAnimation(
      parent: _controller,
      curve: const Interval(400 / 1100, 750 / 1100, curve: Curves.easeOutBack),
    );
    _word = CurvedAnimation(
      parent: _controller,
      curve: const Interval(800 / 1100, 1.0, curve: Curves.easeOut),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    FlutterNativeSplash.remove();
    if (!mounted) return;
    if (!MediaQuery.of(context).disableAnimations) await _controller.forward();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, _, __) => widget.next(context),
        transitionDuration: const Duration(milliseconds: 250),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final bloomCenter = Offset(size.width / 2, size.height * 0.42);
    final stackSize = size.width * 0.52;
    final unit = stackSize / 100;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: BloomPainter(progress: _bloom, center: bloomCenter, screen: size)),
          ),
          Positioned(
            left: bloomCenter.dx - stackSize / 2,
            top: bloomCenter.dy - stackSize / 2,
            child: SizedBox(
              key: const Key('splashStack'),
              width: stackSize,
              height: stackSize,
              child: Stack(
                children: [
                  SplashCard(left: 21 * unit, top: 30 * unit, unit: unit, opacity: 0.35, scale: _backCards),
                  SplashCard(left: 27 * unit, top: 25 * unit, unit: unit, opacity: 0.6, scale: _backCards),
                  SplashCard(
                    left: 37 * unit,
                    top: 20 * unit,
                    unit: unit,
                    opacity: 1,
                    scale: _backCards,
                    rotation: Tween(begin: -30 / 360, end: 12 / 360).animate(_backCards),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: size.height * 0.6,
            child: FadeTransition(
              opacity: _word,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 10 / 30), end: Offset.zero).animate(_word),
                child: Text(
                  context.l10n.appTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.surface,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SplashCard extends StatelessWidget {
  final double left;
  final double top;
  final double unit;
  final double opacity;
  final Animation<double> scale;
  final Animation<double>? rotation;

  const SplashCard({
    super.key,
    required this.left,
    required this.top,
    required this.unit,
    required this.opacity,
    required this.scale,
    this.rotation,
  });

  @override
  Widget build(BuildContext context) {
    Widget card = ScaleTransition(
      scale: scale,
      child: Container(
        width: 42 * unit,
        height: 50 * unit,
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: opacity),
          borderRadius: BorderRadius.circular(10 * unit),
        ),
      ),
    );
    if (rotation != null) card = RotationTransition(turns: rotation!, child: card);
    return Positioned(left: left, top: top, child: card);
  }
}

class BloomPainter extends CustomPainter {
  final Animation<double> progress;
  final Offset center;
  final Size screen;

  BloomPainter({required this.progress, required this.center, required this.screen}) : super(repaint: progress);

  double get maxRadius => [
        center.distance,
        (center - Offset(screen.width, 0)).distance,
        (center - Offset(0, screen.height)).distance,
        (center - Offset(screen.width, screen.height)).distance,
      ].reduce(math.max);

  double get radius => maxRadius * progress.value;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress.value == 0) return;
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.primaryLight, AppColors.primaryDark],
      ).createShader(Offset.zero & size);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(BloomPainter oldDelegate) => oldDelegate.center != center || oldDelegate.screen != screen;
}
