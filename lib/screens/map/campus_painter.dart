import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../theme.dart';
import 'campus_layout.dart';

/// Colors of the code-drawn campus (dusk tones to match the Night Watch theme).
class MapColors {
  static const grass = Color(0xFF16302A);
  static const lawn = Color(0xFF1C3B33);
  static const road = Color(0xFF33445C);
  static const path = Color(0xFF445670);
  static const tree = Color(0xFF0F5C4A);
  static const building = Color(0xFF2E4466);
  static const buildingEdge = Color(0xFF5D7BA8);
  static const label = Color(0xFFE6EDF7);
}

/// Draws the ground, paths, trees, buildings and their names.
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

    // Ground, with a lighter lawn in the middle of the quad.
    canvas.drawRect(Offset.zero & size, Paint()..color = MapColors.grass);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(0.26 * w, 0.40 * h, 0.74 * w, 0.64 * h), Radius.circular(w * 0.03)),
      Paint()..color = MapColors.lawn,
    );

    // Paths: the first one (the main gate road) is wider than the others.
    for (var i = 0; i < campusPaths.length; i++) {
      final line = campusPaths[i];
      final route = Path()..moveTo(px(line.first).dx, px(line.first).dy);
      for (final point in line.skip(1)) {
        route.lineTo(px(point).dx, px(point).dy);
      }
      canvas.drawPath(
        route,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = w * (i == 0 ? 0.035 : 0.022)
          ..color = i == 0 ? MapColors.road : MapColors.path,
      );
    }

    // Trees (decoration).
    for (final tree in campusTrees) {
      canvas.drawCircle(px(tree), w * 0.025, Paint()..color = MapColors.tree);
    }

    // Buildings, then their names.
    for (final place in places.where((p) => p.isBuilding)) {
      _drawBuilding(canvas, size, place);
    }

    // Ring around the building the user searched for.
    final highlighted = places.where((p) => p.id == highlightId);
    if (highlighted.isNotEmpty) {
      final place = highlighted.first;
      final center = Offset(place.x * w, place.y * h);
      canvas.drawCircle(center, w * 0.11, Paint()..color = AppColors.teal.withValues(alpha: 0.18));
      canvas.drawCircle(
        center,
        w * 0.11,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = AppColors.teal,
      );
    }
  }

  void _drawBuilding(Canvas canvas, Size size, Place place) {
    final w = size.width;
    final h = size.height;
    final unitRect = buildingRect(place);
    final rect = Rect.fromLTRB(unitRect.left * w, unitRect.top * h, unitRect.right * w, unitRect.bottom * h);

    // Security mode: buildings with open reports glow in the status color.
    final busy = busyPlaces[place.id];
    if (securityMode && busy != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(5), const Radius.circular(12)),
        Paint()
          ..color = AppColors.forStatus(busy).withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }

    final fill = Paint()..color = MapColors.building;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = securityMode && busy != null ? 3 : 1.5
      ..color = securityMode && busy != null ? AppColors.forStatus(busy) : MapColors.buildingEdge;

    if (place.id == 'dorms') {
      // Apartment style: two blocks side by side with a gap between them.
      final gap = rect.width * 0.06;
      final half = (rect.width - gap) / 2;
      for (final left in [rect.left, rect.left + half + gap]) {
        final block = RRect.fromRectAndRadius(Rect.fromLTWH(left, rect.top, half, rect.height), const Radius.circular(6));
        canvas.drawRRect(block, fill);
        canvas.drawRRect(block, edge);
      }
    } else {
      final block = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      canvas.drawRRect(block, fill);
      canvas.drawRRect(block, edge);
    }

    final label = TextPainter(
      text: TextSpan(
        text: place.name,
        style: TextStyle(color: MapColors.label, fontSize: w * 0.028, fontWeight: FontWeight.w600),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 3,
      ellipsis: '…',
    )..layout(maxWidth: rect.width - 6);
    label.paint(canvas, rect.center - Offset(label.width / 2, label.height / 2));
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
