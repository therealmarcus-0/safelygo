import 'dart:math';
import 'dart:ui';

import '../../data/models.dart';

// The shapes of Scholars University. Everything here is in "map units":
// x and y from 0 to 1, with (0,0) at the top-left, the same units the
// `places` table uses. In polish week, a hand-drawn illustration goes
// underneath at the same size and none of these positions need to change.

/// Width divided by height of the map drawing (a little taller than wide).
const mapAspectRatio = 0.8;

/// How big each building is, in map units. Buildings not listed use the default.
const _buildingSizes = <String, Size>{
  'admissions': Size(0.18, 0.09),
  'chapel': Size(0.14, 0.12),
  'library': Size(0.20, 0.14),
  'data_sciences': Size(0.18, 0.14),
  'dorms': Size(0.20, 0.16),
};
const _defaultBuildingSize = Size(0.12, 0.10);

/// The footprint of a building on the map.
Rect buildingRect(Place place) {
  final size = _buildingSizes[place.id] ?? _defaultBuildingSize;
  return Rect.fromCenter(center: Offset(place.x, place.y), width: size.width, height: size.height);
}

/// Roads and paths as lines through map points. Drawn under the buildings.
const campusPaths = <List<Offset>>[
  // Main gate up to the library door
  [Offset(0.50, 1.00), Offset(0.50, 0.57)],
  // The loop path around the main quad
  [Offset(0.26, 0.40), Offset(0.74, 0.40), Offset(0.74, 0.64), Offset(0.26, 0.64), Offset(0.26, 0.40)],
  // To the chapel
  [Offset(0.26, 0.40), Offset(0.20, 0.40), Offset(0.20, 0.36)],
  // To the data sciences building
  [Offset(0.74, 0.40), Offset(0.80, 0.40), Offset(0.80, 0.35)],
  // The dorm path (passes a blue light phone)
  [Offset(0.50, 0.60), Offset(0.78, 0.60), Offset(0.78, 0.64)],
  // To the campus safety office
  [Offset(0.50, 0.76), Offset(0.42, 0.76)],
];

/// Decoration only: little round trees.
const campusTrees = <Offset>[
  Offset(0.08, 0.12), Offset(0.13, 0.08), Offset(0.34, 0.14), Offset(0.40, 0.20),
  Offset(0.62, 0.12), Offset(0.92, 0.10), Offset(0.07, 0.55), Offset(0.12, 0.62),
  Offset(0.20, 0.90), Offset(0.92, 0.52), Offset(0.93, 0.90),
  Offset(0.64, 0.90), Offset(0.30, 0.52),
];

/// A pond in the south-west corner (decoration): centre and size in map units.
const campusPond = Rect.fromLTWH(0.08, 0.70, 0.16, 0.09);

/// Little flower beds (decoration): centre of each bed.
const campusFlowerBeds = <Offset>[
  Offset(0.42, 0.93), Offset(0.58, 0.93), Offset(0.32, 0.46), Offset(0.68, 0.58), Offset(0.86, 0.86),
];

/// Which building (if any) contains this map point? Used for taps on the map.
Place? buildingAt(Offset point, Iterable<Place> places) {
  for (final place in places) {
    if (place.isBuilding && buildingRect(place).contains(point)) return place;
  }
  return null;
}

// ----------------------------------------------------------------- pins

/// One marker to draw on the map: a single report, or "+N more".
class MapPin {
  const MapPin({required this.position, required this.place, this.report, this.overflow = 0});

  final Offset position; // map units
  final Place place;
  final Report? report; // null for the "+N" pin
  final int overflow; // how many reports the "+N" pin stands for

  bool get isOverflow => report == null;
}

const maxPinsPerBuilding = 6;
const _pinRingRadius = 0.09;

/// Turns reports into pins, grouped by building, in a ring around each one.
/// Resolved reports are left out unless [includeResolved] is true.
/// With more than 6 reports in one building, the first 5 get pins and the
/// 6th pin says "+N" (N = all the rest).
List<MapPin> layoutPins(
  List<Report> reports,
  Map<String, Place> places, {
  required bool includeResolved,
}) {
  final byPlace = <String, List<Report>>{};
  for (final r in reports) {
    if (!includeResolved && r.status == ReportStatus.resolved) continue;
    if (!places.containsKey(r.placeId)) continue; // unknown building: nowhere to draw
    byPlace.putIfAbsent(r.placeId, () => []).add(r);
  }

  final pins = <MapPin>[];
  for (final entry in byPlace.entries) {
    final place = places[entry.key]!;
    final list = entry.value
      // Most urgent first (New, then In Progress, then Resolved), newest first.
      ..sort((a, b) {
        final byStatus = a.status.index.compareTo(b.status.index);
        return byStatus != 0 ? byStatus : b.createdAt.compareTo(a.createdAt);
      });

    final shown = list.length <= maxPinsPerBuilding ? list.length : maxPinsPerBuilding - 1;
    final slots = list.length <= maxPinsPerBuilding ? list.length : maxPinsPerBuilding;
    for (var i = 0; i < slots; i++) {
      final position = _ringPosition(place, i, slots);
      if (i < shown) {
        pins.add(MapPin(position: position, place: place, report: list[i]));
      } else {
        pins.add(MapPin(position: position, place: place, overflow: list.length - shown));
      }
    }
  }
  return pins;
}

Offset _ringPosition(Place place, int index, int count) {
  // Start at the top of the ring and go clockwise.
  final angle = -pi / 2 + index * 2 * pi / count;
  final x = place.x + cos(angle) * _pinRingRadius;
  final y = place.y + sin(angle) * _pinRingRadius * 1.1;
  return Offset(x.clamp(0.04, 0.96), y.clamp(0.04, 0.96));
}

// -------------------------------------------------- decoration (no taps, no data)
// Everything below is scenery only. It is kept clear of the buildings and the
// safety spots (test/map_layout_test.dart checks this), so pins and markers
// never hide behind it.

/// Lamp posts. Each one also casts a warm pool of light (drawn by the animated layer).
const campusLamps = <Offset>[
  Offset(0.285, 0.425), Offset(0.715, 0.425), Offset(0.285, 0.615),
  Offset(0.465, 0.72), Offset(0.535, 0.72),
];

/// Park benches: centre of each, drawn standing (tall and thin).
const campusBenches = <Offset>[Offset(0.30, 0.52), Offset(0.70, 0.50)];

/// A round fountain on the quad: centre, and radius as a share of the map width.
const campusFountain = Offset(0.34, 0.57);
const campusFountainRadius = 0.028;

/// A small car park near the south gate.
const campusParkingLot = Rect.fromLTWH(0.24, 0.84, 0.13, 0.09);

/// A little wooden dock on the south side of the pond.
const campusDock = Rect.fromLTWH(0.15, 0.79, 0.026, 0.035);

/// The two stone gate posts either side of the main road, at the south edge.
const campusGatePosts = <Offset>[Offset(0.455, 0.982), Offset(0.545, 0.982)];

/// A flagpole beside Admissions (the flag waves in the animated layer).
const campusFlagpole = Offset(0.615, 0.84);

/// Bushes along the hedge and around buildings.
const campusBushes = <Offset>[
  Offset(0.34, 0.33), Offset(0.40, 0.33), Offset(0.60, 0.33), Offset(0.66, 0.26),
  Offset(0.93, 0.40), Offset(0.10, 0.36), Offset(0.62, 0.78), Offset(0.38, 0.70),
];

/// All scenery that sits on a spot (not the paths, pond or lot), as a rough
/// footprint in map units. Used by the test that keeps scenery off buildings.
List<Rect> campusSceneryFootprints() => [
      for (final o in campusLamps) Rect.fromCenter(center: o, width: 0.02, height: 0.016),
      for (final o in campusBenches) Rect.fromCenter(center: o, width: 0.02, height: 0.05),
      Rect.fromCenter(center: campusFountain, width: campusFountainRadius * 2, height: campusFountainRadius * 2 / mapAspectRatio),
      campusParkingLot,
      campusDock,
      Rect.fromCenter(center: campusFlagpole, width: 0.03, height: 0.03),
    ];
