import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/screens/map/campus_layout.dart';

import 'fakes.dart';

void main() {
  final places = {for (final p in testPlaces) p.id: p};

  Report report(String id, String place, ReportStatus status, {int minutesAgo = 0}) => Report(
        id: id,
        category: ReportCategory.theft,
        placeId: place,
        status: status,
        createdAt: DateTime(2026, 12, 24, 12).subtract(Duration(minutes: minutesAgo)),
      );

  test('one report makes one pin near its building', () {
    final pins = layoutPins([report('1', 'library', ReportStatus.newReport)], places, includeResolved: false);
    expect(pins, hasLength(1));
    expect(pins.single.report!.id, '1');
    final library = places['library']!;
    expect((pins.single.position - Offset(library.x, library.y)).distance, closeTo(0.09, 0.02));
  });

  test('resolved reports only appear when asked for', () {
    final reports = [report('1', 'library', ReportStatus.resolved), report('2', 'chapel', ReportStatus.newReport)];
    expect(layoutPins(reports, places, includeResolved: false).map((p) => p.report!.id), ['2']);
    expect(layoutPins(reports, places, includeResolved: true), hasLength(2));
  });

  test('reports for an unknown building are skipped, not crashed on', () {
    final pins = layoutPins([report('1', 'nowhere', ReportStatus.newReport)], places, includeResolved: true);
    expect(pins, isEmpty);
  });

  test('pins in one building do not sit on top of each other', () {
    final reports = [for (var i = 0; i < 4; i++) report('$i', 'library', ReportStatus.newReport)];
    final pins = layoutPins(reports, places, includeResolved: false);
    for (var a = 0; a < pins.length; a++) {
      for (var b = a + 1; b < pins.length; b++) {
        expect((pins[a].position - pins[b].position).distance, greaterThan(0.05));
      }
    }
  });

  test('most urgent first: New before In Progress, newest first', () {
    final reports = [
      report('old-new', 'library', ReportStatus.newReport, minutesAgo: 60),
      report('prog', 'library', ReportStatus.inProgress),
      report('fresh-new', 'library', ReportStatus.newReport, minutesAgo: 5),
    ];
    final ids = layoutPins(reports, places, includeResolved: false).map((p) => p.report!.id).toList();
    expect(ids, ['fresh-new', 'old-new', 'prog']);
  });

  test('exactly 6 reports: 6 pins, no overflow pin', () {
    final reports = [for (var i = 0; i < 6; i++) report('$i', 'chapel', ReportStatus.newReport)];
    final pins = layoutPins(reports, places, includeResolved: false);
    expect(pins, hasLength(6));
    expect(pins.where((p) => p.isOverflow), isEmpty);
  });

  test('more than 6 reports: 5 pins and one "+N" pin that counts the rest', () {
    final reports = [for (var i = 0; i < 9; i++) report('$i', 'chapel', ReportStatus.newReport)];
    final pins = layoutPins(reports, places, includeResolved: false);
    expect(pins, hasLength(6));
    final overflow = pins.where((p) => p.isOverflow).single;
    expect(overflow.overflow, 4); // 9 reports - 5 shown
  });

  test('pins never leave the map, even for a building at the edge', () {
    final edge = Place(id: 'edge', name: 'Edge', kind: 'building', x: 0.99, y: 0.01);
    final reports = [for (var i = 0; i < 6; i++) report('$i', 'edge', ReportStatus.newReport)];
    for (final pin in layoutPins(reports, {'edge': edge}, includeResolved: false)) {
      expect(pin.position.dx, inInclusiveRange(0.0, 1.0));
      expect(pin.position.dy, inInclusiveRange(0.0, 1.0));
    }
  });

  test('buildingAt finds the building under a point, and nothing for open grass', () {
    final list = testPlaces;
    expect(buildingAt(const Offset(0.5, 0.5), list)?.id, 'library');
    expect(buildingAt(const Offset(0.2, 0.3), list)?.id, 'chapel');
    expect(buildingAt(const Offset(0.02, 0.02), list), isNull);
    // Safety spots are not buildings, so tapping where one is finds nothing.
    expect(buildingAt(const Offset(0.4, 0.8), list), isNull);
  });

  test('the real campus seed buildings all fit on the map without overlapping', () {
    const seed = [
      Place(id: 'admissions', name: 'a', kind: 'building', x: 0.50, y: 0.86),
      Place(id: 'chapel', name: 'c', kind: 'building', x: 0.20, y: 0.30),
      Place(id: 'library', name: 'l', kind: 'building', x: 0.50, y: 0.50),
      Place(id: 'data_sciences', name: 'd', kind: 'building', x: 0.80, y: 0.28),
      Place(id: 'dorms', name: 'm', kind: 'building', x: 0.78, y: 0.72),
    ];
    const whole = Rect.fromLTWH(0, 0, 1, 1);
    for (final p in seed) {
      final r = buildingRect(p);
      expect(whole.contains(r.topLeft) && whole.contains(r.bottomRight), isTrue, reason: p.id);
    }
    for (var a = 0; a < seed.length; a++) {
      for (var b = a + 1; b < seed.length; b++) {
        expect(buildingRect(seed[a]).overlaps(buildingRect(seed[b])), isFalse, reason: '${seed[a].id} vs ${seed[b].id}');
      }
    }
  });

  test('scenery (lamps, benches, fountain, car park, dock, flagpole) stays off the buildings and safety spots', () {
    // The real campus, as seeded in the database.
    const buildings = [
      Place(id: 'admissions', name: 'a', kind: 'building', x: 0.50, y: 0.86),
      Place(id: 'chapel', name: 'c', kind: 'building', x: 0.20, y: 0.30),
      Place(id: 'library', name: 'l', kind: 'building', x: 0.50, y: 0.50),
      Place(id: 'data_sciences', name: 'd', kind: 'building', x: 0.80, y: 0.28),
      Place(id: 'dorms', name: 'm', kind: 'building', x: 0.78, y: 0.72),
    ];
    const safetySpots = [Offset(0.36, 0.76), Offset(0.50, 0.66), Offset(0.66, 0.60)];
    const whole = Rect.fromLTWH(0, 0, 1, 1);

    for (final scenery in campusSceneryFootprints()) {
      expect(whole.contains(scenery.topLeft) && whole.contains(scenery.bottomRight), isTrue, reason: '$scenery is off the map');
      for (final b in buildings) {
        expect(scenery.overlaps(buildingRect(b).inflate(0.005)), isFalse, reason: '$scenery overlaps ${b.id}');
      }
      for (final spot in safetySpots) {
        // A safety spot's marker is about 0.075 map units wide: keep scenery clear of it.
        expect(scenery.inflate(0.03).contains(spot), isFalse, reason: '$scenery hides the safety spot at $spot');
      }
    }
    for (final bush in campusBushes) {
      for (final b in buildings) {
        expect(buildingRect(b).inflate(0.01).contains(bush), isFalse, reason: 'bush $bush is on ${b.id}');
      }
    }
  });
}
