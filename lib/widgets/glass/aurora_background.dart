import 'dart:math';

import 'package:flutter/material.dart';

import 'motion.dart';

/// The deep navy backdrop with slow, soft pools of teal, indigo and a hint of
/// amber drifting around. Glass needs something colorful behind it to look like
/// glass; flat navy would just show flat navy.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clock = AmbientClock.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        // Its own layer, so the drifting colors do not force the screen above to repaint.
        RepaintBoundary(child: CustomPaint(painter: _AuroraPainter(clock))),
        child,
      ],
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.clock) : super(repaint: clock);
  final Animation<double> clock;

  // Navy base, plus one soft glow each: (color, home x, home y, size, drift speed)
  static const _blobs = [
    (Color(0xFF14B8A6), 0.15, 0.10, 0.95, 1),
    (Color(0xFF6366F1), 0.90, 0.38, 1.05, 2),
    (Color(0xFF0EA5E9), 0.20, 0.78, 0.95, 1),
    (Color(0xFFF59E0B), 0.88, 0.94, 0.55, 2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF0B1424));
    final t = clock.value * 2 * pi;
    for (var i = 0; i < _blobs.length; i++) {
      final (color, x, y, scale, speed) = _blobs[i];
      // A slow loop: after one full turn of the clock it is back where it began.
      final centre = Offset(
        (x + 0.10 * sin(t * speed + i * 1.7)) * size.width,
        (y + 0.07 * cos(t * speed + i * 2.3)) * size.height,
      );
      final radius = size.width * scale;
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: i == 3 ? 0.20 : 0.30), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: centre, radius: radius)),
      );
    }
    // A touch of darkness at the edges keeps text readable and the look moody.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.1,
          colors: const [Color(0x00000000), Color(0x66060C16)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_AuroraPainter old) => old.clock != clock;
}

/// A Scaffold on top of the aurora, for every screen. The Scaffold itself is
/// see-through, so the glass inside it has colors to blur. Because each screen
/// brings its own backdrop, screens slide over each other cleanly.
class GlassScaffold extends StatelessWidget {
  const GlassScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.extendBody = false,
    this.extendBodyBehindAppBar = false,
    this.resizeToAvoidBottomInset,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final bool extendBody;
  final bool extendBodyBehindAppBar;
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: appBar,
        body: body,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: bottomNavigationBar,
        extendBody: extendBody,
        extendBodyBehindAppBar: extendBodyBehindAppBar,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      ),
    );
  }
}
