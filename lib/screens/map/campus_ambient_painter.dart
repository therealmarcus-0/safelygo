import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/models.dart';
import 'campus_layout.dart';
import 'campus_painter.dart';

/// The parts of the campus that move by themselves, drawn on top of the still map:
/// trees swaying, cloud shadows drifting, water shimmering, the fountain splashing,
/// lamps glowing, the flag waving, the antenna light blinking and a few fireflies.
///
/// Everything is a function of the shared clock `t` (0 to 1, repeating), using
/// whole numbers of waves per turn so it joins up with no jump. When motion is
/// off the clock stands still and this just draws one calm frame. It never takes
/// part in taps (the screen wraps it in IgnorePointer).
class CampusAmbientPainter extends CustomPainter {
  CampusAmbientPainter({required this.clock, required this.places}) : super(repaint: clock);

  final Animation<double> clock;
  final List<Place> places;

  static const _twoPi = 2 * pi;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final w = size.width, h = size.height;
    Offset px(Offset unit) => Offset(unit.dx * w, unit.dy * h);

    _pondShimmer(canvas, size, t);
    _fountainSpray(canvas, size, px, t);
    _lampPools(canvas, size, px, t);
    _trees(canvas, size, px, t);
    _flag(canvas, size, px, t);
    _antennaLight(canvas, size, t);
    _fireflies(canvas, size, t);
    _cloudShadows(canvas, size, t);
  }

  // ----------------------------------------------------------------- water

  void _pondShimmer(Canvas canvas, Size size, double t) {
    final w = size.width, h = size.height;
    final pond = Rect.fromLTWH(campusPond.left * w, campusPond.top * h, campusPond.width * w, campusPond.height * h);
    canvas.save();
    canvas.clipPath(Path()..addOval(pond));
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.4;
    for (var i = 0; i < 7; i++) {
      final row = pond.top + pond.height * (0.14 + 0.72 * ((i * 0.37) % 1));
      final x = pond.left + pond.width * (((t * 4 + i * 0.19) % 1.2) - 0.1); // drifts across, then starts again
      final glint = 0.5 + 0.5 * sin(_twoPi * (t * 8 + i * 0.23));
      line.color = Colors.white.withValues(alpha: 0.10 + 0.28 * glint);
      canvas.drawLine(Offset(x, row), Offset(x + w * 0.02 + 5 * glint, row), line);
    }
    // A slow ripple spreading from the middle.
    final ring = (t * 6) % 1;
    canvas.drawOval(
      Rect.fromCenter(center: pond.center, width: pond.width * (0.2 + 0.6 * ring), height: pond.height * (0.2 + 0.6 * ring)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.28 * (1 - ring)),
    );
    canvas.restore();
  }

  void _fountainSpray(Canvas canvas, Size size, Offset Function(Offset) px, double t) {
    final w = size.width;
    final c = px(campusFountain);
    final r = w * campusFountainRadius;
    // Ripples on the water.
    for (var k = 0; k < 2; k++) {
      final ring = (t * 12 + k * 0.5) % 1;
      canvas.drawCircle(
        c,
        r * (0.35 + 0.6 * ring),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.4 * (1 - ring)),
      );
    }
    // Droplets thrown up and falling back in arcs.
    const drops = 12;
    for (var i = 0; i < drops; i++) {
      final p = (t * 24 + i / drops) % 1; // each droplet repeats every 2 seconds
      final spread = (i / (drops - 1) - 0.5) * 2; // -1 .. 1
      final pos = c.translate(spread * r * 0.85 * p, -r * 1.5 * 4 * p * (1 - p) * (1 - spread.abs() * 0.4));
      canvas.drawCircle(pos, 1.1 + 0.6 * (1 - p), Paint()..color = Colors.white.withValues(alpha: 0.85 * (1 - p * 0.6)));
    }
  }

  // ----------------------------------------------------------- light and sky

  void _lampPools(Canvas canvas, Size size, Offset Function(Offset) px, double t) {
    final w = size.width;
    for (var i = 0; i < campusLamps.length; i++) {
      final c = px(campusLamps[i]);
      final breathe = 0.5 + 0.5 * sin(_twoPi * (t * 6 + i * 0.31));
      final radius = w * (0.06 + 0.008 * breathe);
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              MapColors.window.withValues(alpha: 0.26 + 0.07 * breathe),
              MapColors.window.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: radius)),
      );
    }
  }

  void _trees(Canvas canvas, Size size, Offset Function(Offset) px, double t) {
    final w = size.width;
    for (var i = 0; i < campusTrees.length; i++) {
      final c = px(campusTrees[i]);
      final r = w * (i.isEven ? 0.03 : 0.024);
      // A gentle breeze: the top of the tree leans further than its base.
      final sway = sin(_twoPi * (t * 6) + i * 1.3) * r * 0.07;
      final sway2 = sin(_twoPi * (t * 6) + i * 1.3 + 0.5) * r * 0.12;
      canvas.drawCircle(c.translate(sway * 0.3, 0), r, Paint()..color = MapColors.tree);
      canvas.drawCircle(c.translate(-r * 0.25 + sway, -r * 0.25), r * 0.68, Paint()..color = MapColors.treeLight.withValues(alpha: 0.8));
      canvas.drawCircle(c.translate(-r * 0.4 + sway2, -r * 0.42), r * 0.28, Paint()..color = const Color(0xFF5BCB9B).withValues(alpha: 0.55));
      canvas.drawCircle(c.translate(r * 0.3 + sway, r * 0.2), r * 0.35, Paint()..color = MapColors.treeDark.withValues(alpha: 0.55));
    }
  }

  void _flag(Canvas canvas, Size size, Offset Function(Offset) px, double t) {
    final w = size.width;
    final top = px(campusFlagpole).translate(0, -w * 0.085);
    final fw = w * 0.045, fh = w * 0.026;
    final path = Path()..moveTo(top.dx, top.dy);
    const steps = 6;
    for (var i = 1; i <= steps; i++) {
      final x = fw * i / steps;
      path.lineTo(top.dx + x, top.dy + sin(_twoPi * (t * 24) - i * 0.9) * 1.6 * i / steps);
    }
    for (var i = steps; i >= 0; i--) {
      final x = fw * i / steps;
      path.lineTo(top.dx + x, top.dy + fh + sin(_twoPi * (t * 24) - i * 0.9) * 1.6 * i / steps);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xFF14B8A6));
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.5));
  }

  void _antennaLight(Canvas canvas, Size size, double t) {
    final w = size.width, h = size.height;
    for (final place in places.where((p) => p.id == 'data_sciences')) {
      final u = buildingRect(place);
      final rect = Rect.fromLTRB(u.left * w, u.top * h, u.right * w, u.bottom * h);
      final tip = Offset(rect.left + rect.width * 0.18, rect.top + rect.height * 0.2 - rect.height * 0.28);
      final on = sin(_twoPi * (t * 16)) > 0.55; // blinks every three seconds
      if (on) {
        canvas.drawCircle(
          tip,
          7,
          Paint()
            ..color = const Color(0xFFEF4444).withValues(alpha: 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      canvas.drawCircle(tip, 2, Paint()..color = on ? const Color(0xFFFF6B6B) : const Color(0xFF7F2A2A));
    }
  }

  void _fireflies(Canvas canvas, Size size, double t) {
    final w = size.width, h = size.height;
    final rng = Random(5);
    for (var i = 0; i < 12; i++) {
      final bx = 0.06 + rng.nextDouble() * 0.88;
      final by = 0.06 + rng.nextDouble() * 0.88;
      final c = Offset(
        (bx + 0.03 * sin(_twoPi * (t * 3 + i * 0.37))) * w,
        (by + 0.02 * cos(_twoPi * (t * 5 + i * 0.21))) * h,
      );
      final glow = 0.5 + 0.5 * sin(_twoPi * (t * 8 + i * 0.37));
      canvas.drawCircle(c, 5, Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.10 + 0.20 * glow));
      canvas.drawCircle(c, 1.3, Paint()..color = const Color(0xFFFEF9C3).withValues(alpha: 0.35 + 0.6 * glow));
    }
  }

  /// A few soft cloud shadows sliding slowly across the whole campus.
  void _cloudShadows(Canvas canvas, Size size, double t) {
    final w = size.width, h = size.height;
    const clouds = [
      (0.10, 0.22, 0.55, 0.20),
      (0.55, 0.58, 0.70, 0.24),
      (0.85, 0.85, 0.45, 0.17),
    ]; // (start along the way, height on the map, width, depth)
    for (final (start, y, cw, ch) in clouds) {
      final x = (((t + start) % 1) * 1.8 - 0.4) * w; // enters on the left, leaves on the right
      final rect = Rect.fromCenter(center: Offset(x, y * h), width: cw * w, height: ch * h);
      canvas.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.black.withValues(alpha: 0.20), Colors.black.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(CampusAmbientPainter old) => old.clock != clock || old.places != places;
}
