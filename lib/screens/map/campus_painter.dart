import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../theme.dart';
import 'campus_layout.dart';

/// Colors of the code-drawn campus (night-time tones to match the app theme).
class MapColors {
  static const outside = Color(0xFF0C2019); // grass beyond the campus wall
  static const grass = Color(0xFF1B3B30);
  static const grassLight = Color(0xFF2F6B4F);
  static const grassDark = Color(0xFF0F2A21);
  static const lawn = Color(0xFF24493B);
  static const hedge = Color(0xFF0F3B2C);
  static const hedgeLight = Color(0xFF1B6B4A);
  static const pathEdge = Color(0xFF283548);
  static const path = Color(0xFF5A6D88);
  static const road = Color(0xFF2B3748);
  static const asphalt = Color(0xFF232E3D);
  static const tree = Color(0xFF14664F);
  static const treeLight = Color(0xFF1F8C6D);
  static const treeDark = Color(0xFF0E4A3A);
  static const water = Color(0xFF1F5F80);
  static const stone = Color(0xFF8493AB);
  static const wood = Color(0xFF7A5A3A);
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

/// Draws everything on the campus that does NOT move: the ground, paths, pond,
/// scenery, buildings and their names. It is drawn once and kept (the screen puts
/// it in its own layer). Things that move (swaying trees, drifting clouds, shimmering
/// water, lamp light, fireflies) are in `campus_ambient_painter.dart`, on top.
/// Report pins and safety-spot icons are separate widgets above both.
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
    _drawParking(canvas, size);
    _drawPaths(canvas, size, px);
    _drawFountain(canvas, size, px);
    _drawFlowerBeds(canvas, size, px);
    _drawBenches(canvas, size, px);
    _drawTreeShadows(canvas, size, px);
    _drawBushes(canvas, size, px);
    for (final place in places.where((p) => p.isBuilding)) {
      _drawBuilding(canvas, size, place);
    }
    _drawFlagpole(canvas, size, px);
    _drawLampPosts(canvas, size, px);
    _drawHedgeAndWall(canvas, size);
    _drawGate(canvas, size, px);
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
          colors: [Color(0xFF244A3C), MapColors.grass, MapColors.grassDark],
          stops: [0, 0.65, 1],
        ).createShader(rect),
    );

    // Soft lighter patches of lawn.
    final patch = Paint()..color = MapColors.lawn.withValues(alpha: 0.55);
    for (final c in const [Offset(0.16, 0.2), Offset(0.86, 0.12), Offset(0.12, 0.56), Offset(0.88, 0.66), Offset(0.62, 0.9)]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(c.dx * w, c.dy * h), width: w * 0.3, height: h * 0.16), patch);
    }

    // The main quad: a lawn with mowing stripes and a darker edge.
    final quad = RRect.fromRectAndRadius(
      Rect.fromLTRB(0.26 * w, 0.40 * h, 0.74 * w, 0.64 * h),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(quad, Paint()..color = MapColors.lawn);
    canvas.save();
    canvas.clipRRect(quad);
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.04);
    for (var y = quad.top; y < quad.bottom; y += h * 0.04) {
      canvas.drawRect(Rect.fromLTRB(quad.left, y, quad.right, y + h * 0.02), stripe);
    }
    canvas.restore();
    canvas.drawRRect(
      quad.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.black.withValues(alpha: 0.18),
    );

    // Grass texture: thousands of tiny blades would be slow, so ~700 short
    // strokes, always in the same places (seeded), in lighter and darker greens.
    final rng = Random(42);
    final blade = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = max(1, w * 0.0035);
    for (var i = 0; i < 700; i++) {
      final x = rng.nextDouble() * w, y = rng.nextDouble() * h;
      final light = rng.nextBool();
      blade.color = (light ? MapColors.grassLight : MapColors.grassDark).withValues(alpha: light ? 0.30 : 0.45);
      final lean = (rng.nextDouble() - 0.5) * w * 0.008;
      canvas.drawLine(Offset(x, y), Offset(x + lean, y - w * 0.011), blade);
    }
  }

  void _drawPond(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final pond = Rect.fromLTWH(campusPond.left * w, campusPond.top * h, campusPond.width * w, campusPond.height * h);
    // Muddy bank, then a darker rim, then the water with a deep middle.
    canvas.drawOval(pond.inflate(7), Paint()..color = const Color(0xFF16301F));
    canvas.drawOval(pond.inflate(4), Paint()..color = const Color(0xFF0E3345));
    canvas.drawOval(
      pond,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          radius: 1.0,
          colors: [Color(0xFF3B93BC), MapColors.water, Color(0xFF123F58)],
          stops: [0, 0.6, 1],
        ).createShader(pond),
    );
    // Stones round the edge.
    final rng = Random(7);
    for (var i = 0; i < 16; i++) {
      final a = i / 16 * 2 * pi + rng.nextDouble() * 0.2;
      final c = pond.center + Offset(cos(a) * (pond.width / 2 + 5), sin(a) * (pond.height / 2 + 5));
      canvas.drawCircle(c, w * (0.005 + rng.nextDouble() * 0.003), Paint()..color = MapColors.stone.withValues(alpha: 0.75));
    }
    // Reeds on the west bank.
    final reed = Paint()
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2E7D4F);
    for (var i = 0; i < 9; i++) {
      final base = pond.centerLeft + Offset(-3 - rng.nextDouble() * 5, (rng.nextDouble() - 0.5) * pond.height * 0.8);
      canvas.drawLine(base, base + Offset((rng.nextDouble() - 0.3) * 3, -w * 0.02), reed);
    }
    // Lily pads.
    for (final lily in const [Offset(0.8, 0.35), Offset(0.7, 0.6), Offset(0.6, 0.3)]) {
      final c = pond.topLeft + Offset(pond.width * lily.dx, pond.height * lily.dy);
      canvas.drawCircle(c, w * 0.009, Paint()..color = MapColors.treeLight);
      canvas.drawCircle(c.translate(-1, -1), w * 0.004, Paint()..color = const Color(0xFFF9A8D4)); // a little flower
    }
    // The dock: planks out over the water.
    final dock = Rect.fromLTWH(campusDock.left * w, campusDock.top * h, campusDock.width * w, campusDock.height * h);
    canvas.drawRect(dock.shift(const Offset(2, 3)), Paint()..color = Colors.black.withValues(alpha: 0.35));
    canvas.drawRect(dock, Paint()..color = MapColors.wood);
    final plank = Paint()
      ..strokeWidth = 1
      ..color = Colors.black.withValues(alpha: 0.28);
    for (var y = dock.top + 3; y < dock.bottom; y += 3.5) {
      canvas.drawLine(Offset(dock.left, y), Offset(dock.right, y), plank);
    }
  }

  void _drawParking(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final lot = Rect.fromLTWH(campusParkingLot.left * w, campusParkingLot.top * h, campusParkingLot.width * w, campusParkingLot.height * h);
    canvas.drawRRect(RRect.fromRectAndRadius(lot.inflate(3), const Radius.circular(5)), Paint()..color = MapColors.pathEdge);
    canvas.drawRRect(RRect.fromRectAndRadius(lot, const Radius.circular(4)), Paint()..color = MapColors.asphalt);

    // Parking bays: white lines, and a few cars in them.
    const bays = 5;
    final bayW = lot.width / bays;
    final line = Paint()
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.4);
    for (var i = 0; i <= bays; i++) {
      canvas.drawLine(Offset(lot.left + i * bayW, lot.top + 3), Offset(lot.left + i * bayW, lot.top + lot.height * 0.5), line);
    }
    const carColors = [Color(0xFFB91C1C), Color(0xFF2563EB), Color(0xFFE5E7EB), Color(0xFF0F766E)];
    for (final bay in const [0, 1, 3]) {
      _drawCar(canvas, Rect.fromLTWH(lot.left + bay * bayW + bayW * 0.14, lot.top + 5, bayW * 0.72, lot.height * 0.42), carColors[bay % carColors.length]);
    }
  }

  void _drawCar(Canvas canvas, Rect body, Color color) {
    canvas.drawRRect(RRect.fromRectAndRadius(body.shift(const Offset(1.5, 2)), const Radius.circular(3)), Paint()..color = Colors.black.withValues(alpha: 0.4));
    canvas.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(3)), Paint()..color = color);
    // Windscreens and a roof highlight, seen from above.
    final glass = Paint()..color = const Color(0xFF0B1220).withValues(alpha: 0.75);
    canvas.drawRect(Rect.fromLTWH(body.left + body.width * 0.15, body.top + body.height * 0.2, body.width * 0.7, body.height * 0.18), glass);
    canvas.drawRect(Rect.fromLTWH(body.left + body.width * 0.15, body.top + body.height * 0.66, body.width * 0.7, body.height * 0.14), glass);
    canvas.drawRect(Rect.fromLTWH(body.left + body.width * 0.2, body.top + body.height * 0.42, body.width * 0.6, body.height * 0.2), Paint()..color = Colors.white.withValues(alpha: 0.14));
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
      canvas.drawPath(route.shift(const Offset(1.5, 2.5)), stroke(4, Colors.black.withValues(alpha: 0.25))); // shadow under the kerb
      canvas.drawPath(route, stroke(4, MapColors.pathEdge)); // darker edge
      canvas.drawPath(route, stroke(0, isRoad ? MapColors.road : MapColors.path));

      for (final metric in route.computeMetrics()) {
        if (isRoad) {
          // Dashed centre line on the main road.
          final dash = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = Colors.white.withValues(alpha: 0.45);
          for (var d = 0.0; d < metric.length; d += 14) {
            canvas.drawPath(metric.extractPath(d, min(d + 7, metric.length)), dash);
          }
          // A zebra crossing near the gate.
          final cross = metric.length * 0.1;
          final t = metric.getTangentForOffset(cross);
          if (t != null) {
            final stripe = Paint()..color = Colors.white.withValues(alpha: 0.55);
            for (var k = -2; k <= 2; k++) {
              canvas.drawRect(Rect.fromCenter(center: t.position.translate(k * width * 0.17, 0), width: width * 0.09, height: 7), stripe);
            }
          }
        } else {
          // Paving: a faint pattern of stones along the path.
          final seam = Paint()
            ..strokeWidth = 1
            ..color = Colors.black.withValues(alpha: 0.16);
          final glint = Paint()
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: 0.06);
          var row = 0;
          for (var d = 4.0; d < metric.length; d += 7) {
            final t = metric.getTangentForOffset(d);
            if (t == null) continue;
            final n = Offset(-t.vector.dy, t.vector.dx); // across the path
            final half = width / 2 - 1;
            // Alternate rows are shifted a little, like brickwork.
            final shift = (row++ % 2 == 0) ? 0.0 : half * 0.35;
            canvas.drawLine(t.position + n * (-half + shift), t.position + n * (half + shift), seam);
            canvas.drawLine(t.position + n * (-half + shift) + t.vector * 1.2, t.position + n * (half + shift) + t.vector * 1.2, glint);
          }
        }
      }
    }
  }

  void _drawFountain(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    final c = px(campusFountain);
    final r = w * campusFountainRadius;
    canvas.drawCircle(c.translate(2, 3), r + 3, Paint()..color = Colors.black.withValues(alpha: 0.4));
    canvas.drawCircle(c, r + 3, Paint()..color = MapColors.stone); // stone rim
    canvas.drawCircle(c, r + 3, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.3));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(colors: [Color(0xFF58B4D9), Color(0xFF1F6F94)]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(c, r * 0.28, Paint()..color = MapColors.stone); // the centre column
    canvas.drawCircle(c, r * 0.14, Paint()..color = Colors.white.withValues(alpha: 0.85));
  }

  void _drawFlowerBeds(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    const colors = [Color(0xFFF472B6), Color(0xFFFBBF24), Color(0xFFA78BFA), Color(0xFFF87171), Color(0xFFFFFFFF)];
    for (var b = 0; b < campusFlowerBeds.length; b++) {
      final centre = px(campusFlowerBeds[b]);
      final bed = Rect.fromCenter(center: centre, width: w * 0.07, height: w * 0.045);
      canvas.drawOval(bed.inflate(2.5), Paint()..color = MapColors.stone.withValues(alpha: 0.7)); // edging stones
      canvas.drawOval(bed, Paint()..color = const Color(0xFF2C2A22));
      final rng = Random(b * 7 + 3); // same dots every time it is drawn
      // Leaves first, then flowers with a bright centre.
      for (var i = 0; i < 9; i++) {
        final dx = (rng.nextDouble() - 0.5) * w * 0.058;
        final dy = (rng.nextDouble() - 0.5) * w * 0.034;
        canvas.drawCircle(centre.translate(dx, dy), w * 0.006, Paint()..color = const Color(0xFF2F7D4F));
      }
      for (var i = 0; i < 11; i++) {
        final dx = (rng.nextDouble() - 0.5) * w * 0.055;
        final dy = (rng.nextDouble() - 0.5) * w * 0.032;
        final c = centre.translate(dx, dy);
        canvas.drawCircle(c, w * 0.0065, Paint()..color = colors[(i + b) % colors.length]);
        canvas.drawCircle(c, w * 0.0022, Paint()..color = const Color(0xFFFEF3C7));
      }
    }
  }

  void _drawBenches(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    for (final spot in campusBenches) {
      final c = px(spot);
      final bench = Rect.fromCenter(center: c, width: w * 0.014, height: w * 0.045);
      canvas.drawRect(bench.shift(const Offset(1.5, 2)), Paint()..color = Colors.black.withValues(alpha: 0.35));
      canvas.drawRRect(RRect.fromRectAndRadius(bench, const Radius.circular(1.5)), Paint()..color = MapColors.wood);
      // The slats, and a darker back rest.
      final slat = Paint()
        ..strokeWidth = 0.8
        ..color = Colors.black.withValues(alpha: 0.3);
      for (var i = 1; i < 5; i++) {
        canvas.drawLine(Offset(bench.left, bench.top + bench.height * i / 5), Offset(bench.right, bench.top + bench.height * i / 5), slat);
      }
      canvas.drawRect(Rect.fromLTWH(bench.left, bench.top, 2, bench.height), Paint()..color = const Color(0xFF4A3622));
    }
  }

  void _drawTreeShadows(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    for (var i = 0; i < campusTrees.length; i++) {
      final c = px(campusTrees[i]);
      final r = w * (i.isEven ? 0.03 : 0.024);
      // Long soft shadow, and the trunk. The leafy top swaying in the breeze is
      // drawn by the animated layer.
      canvas.drawOval(
        Rect.fromCenter(center: c.translate(r * 0.5, r * 1.0), width: r * 2.4, height: r * 1.1),
        Paint()..color = Colors.black.withValues(alpha: 0.32),
      );
      canvas.drawRect(Rect.fromCenter(center: c.translate(0, r * 0.55), width: r * 0.28, height: r * 0.7), Paint()..color = const Color(0xFF3B2A1C));
    }
  }

  void _drawBushes(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    for (var i = 0; i < campusBushes.length; i++) {
      final c = px(campusBushes[i]);
      final r = w * 0.014;
      canvas.drawOval(Rect.fromCenter(center: c.translate(2, r * 0.8), width: r * 2.4, height: r * 0.9), Paint()..color = Colors.black.withValues(alpha: 0.3));
      canvas.drawCircle(c, r, Paint()..color = MapColors.treeDark);
      canvas.drawCircle(c.translate(-r * 0.3, -r * 0.3), r * 0.65, Paint()..color = MapColors.tree);
      canvas.drawCircle(c.translate(-r * 0.45, -r * 0.45), r * 0.28, Paint()..color = MapColors.treeLight.withValues(alpha: 0.8));
    }
  }

  /// The flagpole beside Admissions (the flag itself waves in the animated layer).
  void _drawFlagpole(Canvas canvas, Size size, Offset Function(Offset) px) {
    final base = px(campusFlagpole);
    canvas.drawCircle(base.translate(1.5, 2), 3, Paint()..color = Colors.black.withValues(alpha: 0.4));
    canvas.drawCircle(base, 2.6, Paint()..color = MapColors.stone);
    canvas.drawLine(base, base.translate(0, -size.width * 0.085), Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFCBD5E1));
  }

  void _drawLampPosts(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    for (final spot in campusLamps) {
      final c = px(spot);
      canvas.drawCircle(c.translate(1.5, 2), w * 0.006, Paint()..color = Colors.black.withValues(alpha: 0.4));
      canvas.drawCircle(c, w * 0.0055, Paint()..color = const Color(0xFF1B2433)); // the post, from above
      canvas.drawCircle(c, w * 0.0035, Paint()..color = MapColors.window); // the lamp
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

    // Shadows: a long soft one thrown to the south-east, and a tight dark one at the base.
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.shift(Offset(w * 0.016, w * 0.026)), const Radius.circular(8)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.shift(const Offset(1, 3)), const Radius.circular(8)),
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );

    final blocks = place.id == 'dorms' ? _splitInTwo(rect) : [rect];
    for (final block in blocks) {
      _drawBlock(canvas, block, wall, place.id, glowing ? AppColors.forStatus(busy) : null);
    }
    switch (place.id) {
      case 'chapel':
        _drawSteeple(canvas, rect, wall);
      case 'data_sciences':
        _drawRoofTech(canvas, rect);
      case 'library':
        _drawLibraryFront(canvas, rect, wall);
      case 'admissions':
        _drawPortico(canvas, rect, wall);
      case 'dorms':
        _drawBalconies(canvas, blocks, wall);
    }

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
    const r = Radius.circular(8);

    // The front wall, with faint brick courses.
    canvas.drawRRect(RRect.fromRectAndRadius(rect, r), Paint()..color = _shade(wall, -0.22));
    final course = Paint()
      ..strokeWidth = 0.7
      ..color = Colors.black.withValues(alpha: 0.18);
    for (var y = front.top + 3; y < front.bottom; y += 3.2) {
      canvas.drawLine(Offset(front.left + 2, y), Offset(front.right - 2, y), course);
    }

    // The roof: lit from the top-left, with shingle lines and a ridge.
    canvas.drawRRect(
      RRect.fromRectAndCorners(roof, topLeft: r, topRight: r),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_shade(wall, 0.14), wall, _shade(wall, -0.06)],
          stops: const [0, 0.55, 1],
        ).createShader(roof),
    );
    final shingle = Paint()
      ..strokeWidth = 0.8
      ..color = Colors.black.withValues(alpha: 0.12);
    for (var y = roof.top + 5; y < roof.bottom - 2; y += 4) {
      canvas.drawLine(Offset(roof.left + 4, y), Offset(roof.right - 4, y), shingle);
    }
    canvas.drawLine(
      Offset(roof.left + 5, roof.center.dy),
      Offset(roof.right - 5, roof.center.dy),
      Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.18),
    ); // the ridge
    canvas.drawRect(roof.deflate(3), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.12)); // roof edge highlight
    // The overhang casts a shadow line on the wall below.
    canvas.drawRect(Rect.fromLTWH(front.left, front.top, front.width, 2.5), Paint()..color = Colors.black.withValues(alpha: 0.35));

    // Lit windows along the front wall (with a warm glow), and a door in the middle.
    final windows = max(2, (rect.width / 16).floor());
    final slot = rect.width / windows;
    final windowPaint = Paint()..color = MapColors.window.withValues(alpha: 0.95);
    final glow = Paint()
      ..color = MapColors.window.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (var i = 0; i < windows; i++) {
      final cx = rect.left + slot * (i + 0.5);
      final win = Rect.fromCenter(center: Offset(cx, front.center.dy + 1), width: min(7, slot * 0.45), height: front.height * 0.42);
      canvas.drawRect(win.inflate(1.5), glow);
      canvas.drawRect(win, windowPaint);
      // A window frame cross.
      canvas.drawLine(win.topCenter, win.bottomCenter, Paint()..color = _shade(wall, -0.3)..strokeWidth = 0.8);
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
    final w = rect.width;
    // Buttresses along the sides.
    final buttress = Paint()..color = _shade(wall, -0.12);
    for (final dx in [rect.left - 2.5, rect.right]) {
      for (var i = 0; i < 3; i++) {
        canvas.drawRect(Rect.fromLTWH(dx, rect.top + rect.height * (0.18 + i * 0.25), 2.5, 5), buttress);
      }
    }
    // The belfry tower, then the tall spire on top.
    final tower = Rect.fromCenter(center: Offset(rect.center.dx, rect.top - rect.height * 0.05), width: w * 0.3, height: rect.height * 0.3);
    canvas.drawRRect(RRect.fromRectAndRadius(tower, const Radius.circular(2)), Paint()..color = _shade(wall, -0.05));
    canvas.drawRRect(RRect.fromRectAndRadius(tower, const Radius.circular(2)), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _shade(wall, 0.3));
    canvas.drawRRect(
      RRect.fromRectAndCorners(Rect.fromCenter(center: tower.center.translate(0, 1), width: tower.width * 0.32, height: tower.height * 0.55), topLeft: const Radius.circular(3), topRight: const Radius.circular(3)),
      Paint()..color = const Color(0xFF0E0B1A),
    ); // the arched belfry opening

    final tip = Offset(rect.center.dx, tower.top - rect.height * 0.42);
    final spire = Path()
      ..moveTo(tower.left - 1, tower.top + 1)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(tower.right + 1, tower.top + 1)
      ..close();
    canvas.drawPath(spire, Paint()..color = _shade(wall, 0.08));
    // Light on one side of the spire, shade on the other.
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(tower.right + 1, tower.top + 1)
        ..lineTo(tip.dx, tower.top + 1)
        ..close(),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    canvas.drawPath(spire, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = _shade(wall, 0.35));
    final cross = Paint()
      ..strokeWidth = 1.6
      ..color = MapColors.window;
    canvas.drawLine(tip.translate(0, -7), tip.translate(0, 1), cross);
    canvas.drawLine(tip.translate(-3.5, -4), tip.translate(3.5, -4), cross);

    // The round "rose window" over the door: stained glass in four colors.
    final rose = Offset(rect.center.dx, rect.bottom - rect.height * 0.30 + rect.height * 0.15);
    final rr = min(rect.width, rect.height) * 0.12;
    const glass = [Color(0xFFEF4444), Color(0xFF3B82F6), Color(0xFFFBBF24), Color(0xFF22C55E)];
    for (var i = 0; i < 4; i++) {
      canvas.drawArc(Rect.fromCircle(center: rose, radius: rr), i * pi / 2, pi / 2, true, Paint()..color = glass[i].withValues(alpha: 0.9));
    }
    canvas.drawCircle(rose, rr, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = _shade(wall, 0.35));
  }

  /// Solar panels, air-conditioning boxes and an antenna mast on the roof.
  void _drawRoofTech(Canvas canvas, Rect rect) {
    final panels = Rect.fromLTWH(rect.left + rect.width * 0.1, rect.top + rect.height * 0.5 - 3, rect.width * 0.46, rect.height * 0.2);
    canvas.drawRect(panels, Paint()..color = const Color(0xFF16305A));
    final grid = Paint()
      ..strokeWidth = 0.7
      ..color = const Color(0xFF7DB2F2).withValues(alpha: 0.7);
    for (var i = 1; i < 6; i++) {
      canvas.drawLine(Offset(panels.left + panels.width * i / 6, panels.top), Offset(panels.left + panels.width * i / 6, panels.bottom), grid);
    }
    canvas.drawLine(panels.centerLeft, panels.centerRight, grid);
    canvas.drawRect(panels, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFFB4D0F5));
    for (final dx in [0.68, 0.8]) {
      final box = Rect.fromLTWH(rect.left + rect.width * dx, rect.top + rect.height * 0.55, rect.width * 0.1, rect.height * 0.11);
      canvas.drawRect(box.shift(const Offset(1, 1.5)), Paint()..color = Colors.black.withValues(alpha: 0.35));
      canvas.drawRect(box, Paint()..color = const Color(0xFF9AA8BD));
      canvas.drawCircle(box.center, box.width * 0.28, Paint()..color = const Color(0xFF55637A)); // the fan
    }
    // The satellite dish.
    final c = Offset(rect.right - rect.width * 0.16, rect.top + rect.height * 0.18);
    canvas.drawCircle(c, 6, Paint()..color = Colors.white.withValues(alpha: 0.85));
    canvas.drawCircle(c, 6, Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF8AA0BF));
    canvas.drawCircle(c, 1.6, Paint()..color = const Color(0xFF8AA0BF));
    // The antenna mast (its red light blinks in the animated layer).
    final mast = Offset(rect.left + rect.width * 0.18, rect.top + rect.height * 0.2);
    canvas.drawLine(mast, mast.translate(0, -rect.height * 0.28), Paint()
      ..strokeWidth = 1.4
      ..color = const Color(0xFFB4C0D4));
    canvas.drawLine(mast.translate(-3, -rect.height * 0.16), mast.translate(3, -rect.height * 0.16), Paint()
      ..strokeWidth = 1
      ..color = const Color(0xFFB4C0D4));
  }

  /// Columns and steps on the front of the library.
  void _drawLibraryFront(Canvas canvas, Rect rect, Color wall) {
    final front = Rect.fromLTRB(rect.left, rect.bottom - rect.height * 0.30, rect.right, rect.bottom);
    final column = Paint()..color = _shade(wall, 0.42).withValues(alpha: 0.85);
    const columns = 6;
    for (var i = 0; i < columns; i++) {
      final x = rect.left + rect.width * (i + 0.5) / columns - rect.width / columns * 0.5 + rect.width / columns * 0.0;
      canvas.drawRect(Rect.fromLTWH(x - 0.9, front.top + 2, 1.8, front.height - 3), column);
    }
    // A pediment (the triangle over the door) and three steps.
    final top = Offset(rect.center.dx, front.top - 4);
    canvas.drawPath(
      Path()
        ..moveTo(rect.center.dx - rect.width * 0.14, front.top + 1)
        ..lineTo(top.dx, top.dy)
        ..lineTo(rect.center.dx + rect.width * 0.14, front.top + 1)
        ..close(),
      Paint()..color = _shade(wall, 0.3).withValues(alpha: 0.9),
    );
    for (var i = 0; i < 3; i++) {
      final stepW = rect.width * (0.22 + i * 0.05);
      canvas.drawRect(Rect.fromCenter(center: Offset(rect.center.dx, rect.bottom + 1.5 + i * 2.4), width: stepW, height: 2.4), Paint()..color = MapColors.stone.withValues(alpha: 0.95 - i * 0.12));
    }
  }

  /// A covered entrance on Admissions.
  void _drawPortico(Canvas canvas, Rect rect, Color wall) {
    final porch = Rect.fromCenter(center: Offset(rect.center.dx, rect.bottom + 3), width: rect.width * 0.4, height: 8);
    canvas.drawRect(porch.shift(const Offset(1.5, 2)), Paint()..color = Colors.black.withValues(alpha: 0.35));
    canvas.drawRect(porch, Paint()..color = _shade(wall, 0.22));
    for (final x in [porch.left + 2, porch.right - 2]) {
      canvas.drawCircle(Offset(x, porch.bottom - 1.5), 1.6, Paint()..color = MapColors.stone);
    }
  }

  void _drawBalconies(Canvas canvas, List<Rect> blocks, Color wall) {
    for (final block in blocks) {
      final front = Rect.fromLTRB(block.left, block.bottom - block.height * 0.30, block.right, block.bottom);
      for (final dx in [0.28, 0.72]) {
        final balcony = Rect.fromCenter(center: Offset(block.left + block.width * dx, front.top - 4), width: block.width * 0.3, height: 4.5);
        canvas.drawRect(balcony.shift(const Offset(0.5, 1.5)), Paint()..color = Colors.black.withValues(alpha: 0.4));
        canvas.drawRect(balcony, Paint()..color = _shade(wall, 0.3));
        canvas.drawLine(balcony.topLeft, balcony.topRight, Paint()
          ..strokeWidth = 0.8
          ..color = Colors.white.withValues(alpha: 0.5)); // the railing
      }
      // A chimney on each block.
      final chimney = Rect.fromLTWH(block.left + block.width * 0.12, block.top + block.height * 0.12, 5, 6);
      canvas.drawRect(chimney.shift(const Offset(1, 1.5)), Paint()..color = Colors.black.withValues(alpha: 0.4));
      canvas.drawRect(chimney, Paint()..color = _shade(wall, -0.3));
    }
  }

  /// Slightly lighter (positive) or darker (negative) version of a color.
  Color _shade(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0)).toColor();
  }

  // ------------------------------------------------------- edge and ring

  /// A clipped hedge just inside a low stone wall, so the map has a clear edge.
  /// There is a gap in the south side where the main road comes in.
  void _drawHedgeAndWall(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const inset = 6.0;
    final hedge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt
      ..strokeWidth = 9
      ..color = MapColors.hedge;
    final gapL = w * 0.46, gapR = w * 0.54;
    final path = Path()
      ..moveTo(gapL, h - inset)
      ..lineTo(inset, h - inset)
      ..lineTo(inset, inset)
      ..lineTo(w - inset, inset)
      ..lineTo(w - inset, h - inset)
      ..lineTo(gapR, h - inset);
    canvas.drawPath(path, hedge);

    // Leafy bumps along the hedge (same ones every time).
    final rng = Random(11);
    final bump = Paint();
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        final t = metric.getTangentForOffset(d);
        if (t == null) continue;
        bump.color = (rng.nextBool() ? MapColors.hedgeLight : MapColors.tree).withValues(alpha: 0.55);
        canvas.drawCircle(t.position.translate((rng.nextDouble() - 0.5) * 3, (rng.nextDouble() - 0.5) * 3), 2.4 + rng.nextDouble() * 1.8, bump);
      }
    }

    // The stone wall on the outer edge, with a lit top.
    final wall = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF3A4A5E);
    canvas.drawRect(Rect.fromLTWH(1.5, 1.5, w - 3, h - 3), wall);
    canvas.drawRect(Rect.fromLTWH(0.8, 0.8, w - 1.6, h - 1.6), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.16));
  }

  /// Two stone gate posts with lanterns where the road enters the campus.
  void _drawGate(Canvas canvas, Size size, Offset Function(Offset) px) {
    final w = size.width;
    for (final spot in campusGatePosts) {
      final c = px(spot);
      final post = Rect.fromCenter(center: c, width: w * 0.034, height: w * 0.034);
      canvas.drawRect(post.shift(const Offset(2, 3)), Paint()..color = Colors.black.withValues(alpha: 0.4));
      canvas.drawRect(post, Paint()..color = MapColors.stone);
      canvas.drawRect(post.deflate(3), Paint()..color = const Color(0xFF9DAAC0)); // the stone cap
      canvas.drawRect(post, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.3));
      canvas.drawCircle(c, w * 0.0065, Paint()..color = MapColors.window); // the lantern on top
    }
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
