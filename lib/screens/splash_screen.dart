import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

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
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: widget.next));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final bloomDiameter = 2 * math.sqrt(size.width * size.width + size.height * size.height);
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Stack(
        children: [
          Align(
            alignment: const Alignment(0, -0.16),
            child: ScaleTransition(
              scale: _bloom,
              child: Container(
                width: bloomDiameter,
                height: bloomDiameter,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primaryLight, AppColors.primaryDark],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0, -0.16),
            child: SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                children: [
                  SplashCard(left: 25.2, top: 36, opacity: 0.35, scale: _backCards),
                  SplashCard(left: 32.4, top: 30, opacity: 0.6, scale: _backCards),
                  SplashCard(
                    left: 44.4,
                    top: 24,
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
                child: const Text(
                  'Pickfew',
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
  final double opacity;
  final Animation<double> scale;
  final Animation<double>? rotation;

  const SplashCard({
    super.key,
    required this.left,
    required this.top,
    required this.opacity,
    required this.scale,
    this.rotation,
  });

  @override
  Widget build(BuildContext context) {
    Widget card = ScaleTransition(
      scale: scale,
      child: Container(
        width: 50.4,
        height: 60,
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: opacity),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
    if (rotation != null) card = RotationTransition(turns: rotation!, child: card);
    return Positioned(left: left, top: top, child: card);
  }
}
