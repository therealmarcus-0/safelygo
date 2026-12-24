import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../theme.dart';
import 'campus_layout.dart';

/// Colors of the code-drawn campus (night-time tones to match the app theme).
class MapColors {
  static const outside = Color(0xFF0E241D); // grass beyond the campus wall
  static const grass = Color(0xFF1B3B30);
  static const lawn = Color(0xFF24493B);
  static const pathEdge = Color(0xFF283548);
  static const path = Color(0xFF5A6D88);
  static const road = Color(0xFF2B3748);
  static const tree = Color(0xFF14664F);
  static const treeLight = Color(0xFF1F8C6D);
  static const water = Color(0xFF1F5F80);
  static const label = Color(0xFFF2F6FC);
  static const window = Color(0xFFFFE2A0);

  /// Each building has its own wall color so the campus is easy to read.
  static const buildings = <String, Color>{
    'library': Color(0xFF3D5584),
    'chapel': Color(0xFF574A7C),
    'data_sciences': Color(0xFF2F6677),
    'admissions': Color(0xFF6B5340),
    'dorms': Color(0xFF7A4A55),
  };
  static const defaultBuilding = Color(0xFF3F5478);
}

const _font = 'Roboto';

/// Draws the ground, paths, pond, trees, buildings and their names.
/// Report pins and safety-spot icons are separate widgets drawn on top.
class CampusPainter extends CustomPainter {
  CampusPainter({
    required this.places,
    required this.securityMode,
    required this.busyPlaces,
    this.highlightId,
  });

  final List<Place> places;
  final bool securityMode;

  /// Buildings that currently have open reports, with the most urgent status.
  /// In Security mode these get a glowing outline.
  final Map<String, ReportStatus> busyPlaces;
  final String? highlightId;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Offset px(Offset unit) => Offset(unit.dx * w, unit.dy * h);

    _drawGround(canvas, size);
    _drawPond(canvas, size);
    _drawPaths(canvas, size, px);
    _drawFlowerBeds(canvas, size, px);
    _drawTrees(canvas, size, px);
    for (final place in places.where((p) => p.isBuilding)) {
      _drawBuilding(canvas, size, place);
    }
    _drawWall(canvas, size);
    _drawHighlight(canvas, size);
  }

  // ---------------------------------------------------------------- ground

  void _drawGround(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.1),
          radius: 0.95,
          colors: [Color(0xFF244A3C), MapColors.grass],
        ).createShader(rect),
    );

    // Soft lighter patches of lawn.
    final patch = Paint()..color = MapColors.lawn.withValues(alpha: 0.55);
    for (final c in const [Offset(0.16, 0.2), Offset(0.86, 0.12), Offset(0.12, 0.56), Offset(0.88, 0.66), Offset(0.62, 0.9)]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(c.dx * w, c.dy * h), width: w * 0.3, height: h * 0.16), patch);
    }

    // The main quad: a lawn with mowing stripes.
    final quad = RRect.fromRectAndRadius(
      Rect.fromLTRB(0.26 * w, 0.40 * h, 0.74 * w, 0.64 * h),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(quad, Paint()..color = MapColors.lawn);
    canvas.save();
    canvas.clipRRect(quad);
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.035);
    for (var y = quad.top; y < quad.bottom; y += h * 0.04) {
      canvas.drawRect(Rect.fromLTRB(quad.left, y, quad.right, y + h * 0.02), stripe);
    }
    canvas.restore();
  }

  void _drawPond(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final pond = Rect.fromLTWH(campusPond.left * w, campusPond.top * h, campusPond.width * w, campusPond.height * h);
    canvas.drawOval(pond.inflate(4), Paint()..color = const Color(0xFF0E3345)); // muddy shore
    canvas.drawOval(
      pond,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B7BA3), MapColors.water],
        ).createShader(pond),
    );
    final ripple = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.25);
    canvas.drawOval(Rect.fromCenter(center: pond.center.translate(-pond.width * 0.1, -pond.height * 0.05), width: pond.width * 0.5, height: pond.height * 0.4), ripple);
    canvas.drawOval(Rect.fromCenter(center: pond.center.translate(pond.width * 0.15, pond.height * 0.12), width: pond.width * 0.28, height: pond.height * 0.22), ripple);
    for (final lily in const [Offset(0.8, 0.35), Offset(0.7, 0.6)]) {
      canvas.drawCircle(pond.topLeft + Offset(pond.width * lily.dx, pond.height * lily.dy), w * 0.009, Paint()..color = MapColors.treeLight);
    }
  }

  // ----------------------------------------------------------------- paths

  void _drawPaths(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    for (var i = 0; i < campusPaths.length; i++) {
      final line = campusPaths[i];
      final route = Path()..moveTo(px(line.first).dx, px(line.first).dy);
      for (final point in line.skip(1)) {
        route.lineTo(px(point).dx, px(point).dy);
      }
      final isRoad = i == 0;
      final width = w * (isRoad ? 0.04 : 0.024);
      Paint stroke(double extra, Color color) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = width + extra
        ..color = color;
      canvas.drawPath(route, stroke(4, MapColors.pathEdge)); // darker edge
      canvas.drawPath(route, stroke(0, isRoad ? MapColors.road : MapColors.path));
      if (isRoad) {
        // Dashed centre line on the main road.
        final dash = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: 0.45);
        for (final metric in route.computeMetrics()) {
          for (var d = 0.0; d < metric.length; d += 14) {
            canvas.drawPath(metric.extractPath(d, min(d + 7, metric.length)), dash);
          }
        }
      }
    }
  }

  void _drawFlowerBeds(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    const colors = [Color(0xFFF472B6), Color(0xFFFBBF24), Color(0xFFA78BFA), Color(0xFFF87171)];
    for (var b = 0; b < campusFlowerBeds.length; b++) {
      final centre = px(campusFlowerBeds[b]);
      canvas.drawOval(
        Rect.fromCenter(center: centre, width: w * 0.07, height: w * 0.045),
        Paint()..color = const Color(0xFF2C2A22),
      );
      final rng = Random(b * 7 + 3); // same dots every time it is drawn
      for (var i = 0; i < 7; i++) {
        final dx = (rng.nextDouble() - 0.5) * w * 0.055;
        final dy = (rng.nextDouble() - 0.5) * w * 0.032;
        canvas.drawCircle(centre.translate(dx, dy), w * 0.006, Paint()..color = colors[(i + b) % colors.length]);
      }
    }
  }

  void _drawTrees(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    for (var i = 0; i < campusTrees.length; i++) {
      final c = px(campusTrees[i]);
      final r = w * (i.isEven ? 0.03 : 0.024);
      canvas.drawOval(
        Rect.fromCenter(center: c.translate(r * 0.35, r * 0.9), width: r * 2.1, height: r * 0.9),
        Paint()..color = Colors.black.withValues(alpha: 0.3),
      );
      canvas.drawCircle(c, r, Paint()..color = MapColors.tree);
      canvas.drawCircle(c.translate(-r * 0.25, -r * 0.25), r * 0.62, Paint()..color = MapColors.treeLight.withValues(alpha: 0.8));
    }
  }

  // ------------------------------------------------------------- buildings

  void _drawBuilding(Canvas canvas, Size size, Place place) {
    final w = size.width, h = size.height;
    final u = buildingRect(place);
    final rect = Rect.fromLTRB(u.left * w, u.top * h, u.right * w, u.bottom * h);
    final wall = MapColors.buildings[place.id] ?? MapColors.defaultBuilding;
    final busy = busyPlaces[place.id];
    final glowing = securityMode && busy != null;

    // Security mode: busy buildings glow in their status color.
    if (glowing) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(6), const Radius.circular(14)),
        Paint()
          ..color = AppColors.forStatus(busy).withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }

    // Drop shadow.
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.shift(const Offset(4, 7)), const Radius.circular(8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    final blocks = place.id == 'dorms' ? _splitInTwo(rect) : [rect];
    for (final block in blocks) {
      _drawBlock(canvas, block, wall, place.id, glowing ? AppColors.forStatus(busy) : null);
    }
    if (place.id == 'chapel') _drawSteeple(canvas, rect, wall);
    if (place.id == 'data_sciences') _drawDish(canvas, rect);

    // The name, on a dark pill so it reads over any roof color.
    final label = TextPainter(
      text: TextSpan(
        text: place.name,
        style: TextStyle(fontFamily: _font, color: MapColors.label, fontSize: w * 0.029, fontWeight: FontWeight.w700, height: 1.1),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 3,
      ellipsis: '…',
    )..layout(maxWidth: rect.width - 8);
    final roofCentre = Offset(rect.center.dx, rect.top + rect.height * 0.38);
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(center: roofCentre, width: label.width + 10, height: label.height + 6),
      const Radius.circular(6),
    );
    canvas.drawRRect(pill, Paint()..color = Colors.black.withValues(alpha: 0.5));
    label.paint(canvas, roofCentre - Offset(label.width / 2, label.height / 2));
  }

  List<Rect> _splitInTwo(Rect rect) {
    final gap = rect.width * 0.07;
    final half = (rect.width - gap) / 2;
    return [Rect.fromLTWH(rect.left, rect.top, half, rect.height), Rect.fromLTWH(rect.left + half + gap, rect.top, half, rect.height)];
  }

  /// One block: a lit roof on top, a darker front wall with windows and a door.
  void _drawBlock(Canvas canvas, Rect rect, Color wall, String id, Color? edgeColor) {
    final front = Rect.fromLTRB(rect.left, rect.bottom - rect.height * 0.30, rect.right, rect.bottom);
    final roof = Rect.fromLTRB(rect.left, rect.top, rect.right, front.top);
    final r = const Radius.circular(8);

    canvas.drawRRect(RRect.fromRectAndRadius(rect, r), Paint()..color = _shade(wall, -0.22)); // wall
    canvas.drawRRect(
      RRect.fromRectAndCorners(roof, topLeft: r, topRight: r),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_shade(wall, 0.12), wall],
        ).createShader(roof),
    );
    canvas.drawRect(roof.deflate(3), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.12)); // roof edge highlight

    // Lit windows along the front wall, and a door in the middle.
    final windows = max(2, (rect.width / 16).floor());
    final slot = rect.width / windows;
    final windowPaint = Paint()..color = MapColors.window.withValues(alpha: 0.9);
    for (var i = 0; i < windows; i++) {
      final cx = rect.left + slot * (i + 0.5);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, front.center.dy), width: min(7, slot * 0.45), height: front.height * 0.42),
        windowPaint,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromCenter(center: Offset(rect.center.dx, front.bottom - 4), width: 8, height: 9),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF2A1F18),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, r),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = edgeColor != null ? 3 : 1.5
        ..color = edgeColor ?? _shade(wall, 0.3),
    );
  }

  void _drawSteeple(Canvas canvas, Rect rect, Color wall) {
    final tip = Offset(rect.center.dx, rect.top - rect.height * 0.32);
    final spire = Path()
      ..moveTo(rect.center.dx - rect.width * 0.14, rect.top + 2)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(rect.center.dx + rect.width * 0.14, rect.top + 2)
      ..close();
    canvas.drawPath(spire, Paint()..color = _shade(wall, 0.05));
    canvas.drawPath(spire, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = _shade(wall, 0.35));
    final cross = Paint()
      ..strokeWidth = 1.6
      ..color = MapColors.window;
    canvas.drawLine(tip.translate(0, -7), tip.translate(0, 1), cross);
    canvas.drawLine(tip.translate(-3.5, -4), tip.translate(3.5, -4), cross);
  }

  void _drawDish(Canvas canvas, Rect rect) {
    final c = Offset(rect.right - rect.width * 0.16, rect.top + rect.height * 0.18);
    canvas.drawCircle(c, 6, Paint()..color = Colors.white.withValues(alpha: 0.85));
    canvas.drawCircle(c, 6, Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF8AA0BF));
    canvas.drawCircle(c, 1.6, Paint()..color = const Color(0xFF8AA0BF));
  }

  /// Slightly lighter (positive) or darker (negative) version of a color.
  Color _shade(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0)).toColor();
  }

  // ------------------------------------------------------- edge and ring

  /// A low stone wall around the campus, so the map has a clear edge.
  void _drawWall(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(1.5, 1.5, size.width - 3, size.height - 3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFF3A4A5E),
    );
  }

  void _drawHighlight(Canvas canvas, Size size) {
    final highlighted = places.where((p) => p.id == highlightId);
    if (highlighted.isEmpty) return;
    final place = highlighted.first;
    final centre = Offset(place.x * size.width, place.y * size.height);
    final radius = size.width * 0.11;
    canvas.drawCircle(centre, radius, Paint()..color = AppColors.teal.withValues(alpha: 0.18));
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AppColors.teal,
    );
  }

  @override
  bool shouldRepaint(CampusPainter old) =>
      old.places != places ||
      old.securityMode != securityMode ||
      old.highlightId != highlightId ||
      !_sameBusy(old.busyPlaces, busyPlaces);

  bool _sameBusy(Map<String, ReportStatus> a, Map<String, ReportStatus> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }
}
