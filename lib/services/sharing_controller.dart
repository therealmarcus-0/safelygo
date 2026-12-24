import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/position_tracker.dart';
import '../data/repositories.dart';

/// Runs MY location share for the whole app: start, stop, the timer, and (in
/// Live mode) turning real movement into map positions.
///
/// Safety rules it keeps:
///  * sharing is off until the person starts it
///  * it ends by itself when the timer runs out
///  * only map positions (0 to 1) are sent, never real coordinates
///  * nothing about positions is printed or logged
class SharingController extends ChangeNotifier {
  SharingController({
    required LocationShareRepository repository,
    required PositionTracker tracker,
    DateTime Function()? now,
    this.minSecondsBetweenUpdates = 4,
  })  : _repo = repository,
        // ignore: prefer_initializing_formals (private fields cannot be named parameters)
        _tracker = tracker,
        _now = now ?? DateTime.now;

  final LocationShareRepository _repo;
  final PositionTracker _tracker;
  final DateTime Function() _now;
  final int minSecondsBetweenUpdates;

  LocationShare? _current;
  String? _error;
  bool _busy = false;
  Timer? _expiryTimer;
  StreamSubscription<GeoFix>? _fixes;
  MapProjector? _projector;
  DateTime? _lastSent;
  bool _disposed = false;

  /// Goes up every time sharing ends (stop, expiry, log out). A slow network
  /// call that started BEFORE the end checks it afterwards and gives up, so a
  /// late reply can never switch sharing back on for someone who logged out.
  int _generation = 0;

  LocationShare? get current => _current;
  bool get isSharing => _current != null;
  String? get error => _error;
  bool get busy => _busy;

  /// Call once after sign-in: picks up a share that is still running (for
  /// example after the app was closed and opened again).
  Future<void> load() async {
    // Already running (load is called on every token refresh): leave it alone.
    if (isSharing || _busy) return;
    final generation = _generation;
    final existing = await _repo.loadMine();
    if (_disposed || generation != _generation || isSharing) return;
    if (existing != null && existing.isActive(_now())) {
      _current = existing;
      _beginTimers();
      if (existing.mode == ShareMode.live) {
        await _startTracking(Offset(existing.x, existing.y));
      }
    }
    _notify();
  }

  /// Starts sharing from [start] (the building the person chose).
  /// Returns false and sets [error] if it could not start.
  Future<bool> start({
    required int minutes,
    required bool untilArrive,
    required ShareMode mode,
    required Place start,
  }) async {
    if (_busy || isSharing) return false;
    final generation = _generation;
    _busy = true;
    _error = null;
    _notify();
    try {
      if (mode == ShareMode.live) {
        final status = await _tracker.prepare();
        if (generation != _generation) return false; // logged out meanwhile
        if (status != TrackerStatus.ready) {
          _error = switch (status) {
            TrackerStatus.serviceOff => 'Turn on location services on your phone to use Live mode.',
            TrackerStatus.permissionDeniedForever =>
              'Location permission is blocked. Allow it in your phone settings, or use Demo mode.',
            _ => 'SafelyGo needs location permission for Live mode. You can also use Demo mode.',
          };
          return false;
        }
      }
      final started = await _repo.start(
        minutes: minutes,
        x: start.x,
        y: start.y,
        mode: mode,
        untilArrive: untilArrive,
      );
      if (generation != _generation || _disposed) {
        // Logged out (or stopped) while the server was starting it: undo it.
        unawaited(_repo.stop().catchError((_) {}));
        return false;
      }
      _current = started;
      _beginTimers();
      if (mode == ShareMode.live) await _startTracking(Offset(start.x, start.y));
      return true;
    } on FriendlyException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// Demo mode: put my pin at a new map position (tap or drag).
  Future<void> moveTo(double x, double y) async {
    final share = _current;
    if (share == null || share.mode != ShareMode.demo) return;
    await _sendPosition(x, y, force: true);
  }

  /// Stops sharing right now.
  ///
  /// The server is asked FIRST. If that fails (for example no signal), sharing
  /// stays ON and an error is shown, so the screen never claims "off" while
  /// contacts can still see you. The timer still ends it by itself.
  Future<void> stop() async {
    if (_current == null) return;
    _error = null;
    _notify();
    try {
      await _repo.stop();
    } on FriendlyException catch (e) {
      _error = e.message;
      _notify();
      return;
    }
    _endLocally();
    _notify();
  }

  /// Forget everything without calling the server (used when logging out).
  void reset() {
    _endLocally();
    _error = null;
    _notify();
  }

  // ------------------------------------------------------------- internals

  void _beginTimers() {
    _expiryTimer?.cancel();
    _expiryTimer = Timer.periodic(const Duration(seconds: 1), (_) => _checkExpiry());
  }

  void _checkExpiry() {
    final share = _current;
    if (share != null && !share.isActive(_now())) {
      _endLocally();
      _notify();
      // Best effort: the server also hides it and deletes it on its own.
      unawaited(_repo.stop().catchError((_) {}));
    }
  }

  Future<void> _startTracking(Offset anchor) async {
    _projector = MapProjector(anchor: anchor);
    await _fixes?.cancel();
    _fixes = _tracker.fixes().listen((fix) {
      final point = _projector!.project(fix);
      _sendPosition(point.dx, point.dy);
    }, onError: (_) {
      _error = 'Lost your location signal. Your pin stays where it was.';
      _notify();
    });
  }

  Future<void> _sendPosition(double x, double y, {bool force = false}) async {
    final share = _current;
    if (share == null) return;
    final now = _now();
    final last = _lastSent;
    if (!force && last != null && now.difference(last).inSeconds < minSecondsBetweenUpdates) return;
    _lastSent = now;
    _current = share.movedTo(x, y); // the screen moves right away
    _notify();
    try {
      await _repo.updatePosition(x, y);
    } on FriendlyException catch (e) {
      if (e.message.contains('already ended')) {
        _endLocally();
      } else {
        _error = e.message;
      }
      _notify();
    }
  }

  void _endLocally() {
    _generation++;
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _fixes?.cancel();
    _fixes = null;
    _projector = null;
    _lastSent = null;
    _current = null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _endLocally();
    super.dispose();
  }
}
