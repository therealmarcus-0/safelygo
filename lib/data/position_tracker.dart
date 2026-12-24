import 'dart:math';
import 'dart:ui';

import 'package:geolocator/geolocator.dart';

/// A real-world position from the phone. It stays on the phone: only the
/// converted map position (0 to 1) is ever sent anywhere, and nothing here is
/// ever printed or logged.
class GeoFix {
  const GeoFix(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
}

enum TrackerStatus { ready, permissionDenied, permissionDeniedForever, serviceOff }

/// Gives the app real movement for Live mode. Tests use a fake.
abstract class PositionTracker {
  /// Checks (and asks for) location permission.
  Future<TrackerStatus> prepare();

  /// Fixes while the app is open.
  Stream<GeoFix> fixes();
}

class GeolocatorTracker implements PositionTracker {
  @override
  Future<TrackerStatus> prepare() async {
    if (!await Geolocator.isLocationServiceEnabled()) return TrackerStatus.serviceOff;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.denied:
        return TrackerStatus.permissionDenied;
      case LocationPermission.deniedForever:
        return TrackerStatus.permissionDeniedForever;
      default:
        return TrackerStatus.ready;
    }
  }

  @override
  Stream<GeoFix> fixes() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 4),
    ).map((p) => GeoFix(p.latitude, p.longitude));
  }
}

/// Turns real movement into movement on the made-up campus drawing.
///
/// The first fix is pinned to the building the person chose. After that, every
/// metre they really walk moves the pin the same distance on the drawing,
/// where the drawing stands for a campus [widthMeters] by [heightMeters].
class MapProjector {
  MapProjector({
    required this.anchor,
    this.widthMeters = 400,
    this.heightMeters = 500,
  });

  /// Where the first fix lands on the map (the chosen starting building).
  final Offset anchor;
  final double widthMeters;
  final double heightMeters;

  GeoFix? _origin;

  /// Converts a fix to a map position, clamped so the pin stays on the map.
  Offset project(GeoFix fix) {
    final origin = _origin ??= fix;
    final east = (fix.longitude - origin.longitude) * 111320 * cos(origin.latitude * pi / 180);
    final north = (fix.latitude - origin.latitude) * 110540;
    final x = anchor.dx + east / widthMeters;
    final y = anchor.dy - north / heightMeters; // the map's y grows downward
    return Offset(x.clamp(0.02, 0.98), y.clamp(0.02, 0.98));
  }
}
