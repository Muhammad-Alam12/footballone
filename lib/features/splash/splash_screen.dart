import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/onboarding/onboarding_store.dart';

/// Animated splash that takes over from the native launch screen (same navy
/// background and logo, so the hand-off is seamless): the ring scales and
/// fades in, the pulse line draws itself, a glow pulses out, and a ball
/// bounces under the wordmark. Then it goes to onboarding (first launch) or
/// to Matches.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, this.duration = const Duration(milliseconds: 1600), this.onFinished});

  final Duration duration;

  /// Tests and previews override where the splash goes.
  final VoidCallback? onFinished;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_finish);
  }

  void _finish() {
    if (!mounted) return;
    if (widget.onFinished != null) {
      widget.onFinished!();
      return;
    }
    final done = ref.read(onboardingCompletedProvider);
    context.go(routeAfterSplash(onboardingCompleted: done));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy800,
      body: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => SplashArt(t: _c.value),
        ),
      ),
    );
  }
}

/// The splash drawing at animation time [t] (0..1). Public so screenshots
/// can render a single frame.
class SplashArt extends StatelessWidget {
  const SplashArt({super.key, required this.t});

  final double t;

  static double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final appear = Curves.easeOutBack.transform(_seg(t, 0, 0.35));
    final fade = _seg(t, 0, 0.25);
    final draw = Curves.easeInOut.transform(_seg(t, 0.15, 0.6));
    final glow = _seg(t, 0.45, 1);
    final text = Curves.easeOut.transform(_seg(t, 0.4, 0.75));
    final ball = _seg(t, 0.5, 1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: fade,
          child: Transform.scale(
            scale: 0.6 + 0.4 * appear,
            child: SizedBox(
              width: 168,
              height: 168,
              child: CustomPaint(
                painter: PulseLogoPainter(draw: draw, glow: glow),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Opacity(
          opacity: text,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - text)),
            child: const Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Goal',
                    style: TextStyle(color: Colors.white),
                  ),
                  TextSpan(
                    text: 'Pulse',
                    style: TextStyle(color: AppColors.green),
                  ),
                ],
              ),
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -0.5),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: 120,
          height: 36,
          child: CustomPaint(painter: _BouncingBallPainter(t: ball)),
        ),
      ],
    );
  }
}

/// Green ring with the white heartbeat line of the app icon.
class PulseLogoPainter extends CustomPainter {
  const PulseLogoPainter({this.draw = 1, this.glow = 0});

  /// How much of the pulse line is drawn (0..1).
  final double draw;

  /// Expanding glow ring progress (0..1), 0 = none.
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.34;
    canvas.drawCircle(
      c,
      r * 1.05,
      Paint()
        ..shader = RadialGradient(
          colors: [AppColors.green.withValues(alpha: 0.28), AppColors.green.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.05)),
    );
    if (glow > 0 && glow < 1) {
      canvas.drawCircle(
        c,
        r * (1 + 0.45 * glow),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = AppColors.green.withValues(alpha: 0.5 * (1 - glow)),
      );
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * 0.045
        ..color = AppColors.green,
    );
    // Heartbeat line, in icon proportions.
    final w = size.width;
    final h = size.height;
    final pts = <Offset>[
      Offset(w * 0.05, h * 0.5),
      Offset(w * 0.33, h * 0.5),
      Offset(w * 0.40, h * 0.36),
      Offset(w * 0.46, h * 0.66),
      Offset(w * 0.53, h * 0.27),
      Offset(w * 0.59, h * 0.60),
      Offset(w * 0.63, h * 0.5),
      Offset(w * 0.95, h * 0.5),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.05
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white;
    if (draw >= 1) {
      canvas.drawPath(path, line);
      return;
    }
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * draw), line);
    }
  }

  @override
  bool shouldRepaint(covariant PulseLogoPainter old) => old.draw != draw || old.glow != glow;
}

/// A small ball bouncing three times with a squash on landing and a shadow.
class _BouncingBallPainter extends CustomPainter {
  const _BouncingBallPainter({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    const bounces = 3;
    final phase = (t * bounces) % 1;
    final decay = math.pow(0.55, (t * bounces).floor()).toDouble();
    final height = 4 * phase * (1 - phase) * decay; // 0 on the ground, 1 at the top
    final ballR = size.height * 0.16;
    final ground = size.height - 4;
    final x = size.width * (0.2 + 0.6 * t);
    final y = ground - ballR - height * (size.height - ballR * 2 - 4);
    final squash = height < 0.08 ? 1.15 : 1.0;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, ground), width: ballR * 2.2 * (1 - height * 0.4), height: 4),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(squash, 1 / squash);
    canvas.rotate(t * math.pi * 4);
    canvas.drawCircle(Offset.zero, ballR, Paint()..color = Colors.white);
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: ballR)));
    final patch = Paint()..color = AppColors.navy800;
    canvas.drawCircle(Offset.zero, ballR * 0.36, patch);
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * math.pi / 5;
      canvas.drawCircle(Offset(math.cos(a), math.sin(a)) * ballR * 0.9, ballR * 0.22, patch);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BouncingBallPainter old) => old.t != t;
}
