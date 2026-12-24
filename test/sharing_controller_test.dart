import 'dart:math';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/data/position_tracker.dart';
import 'package:safelygo/services/sharing_controller.dart';

import 'fakes.dart';

/// A fix that is [east] metres east and [north] metres north of (40.0, -75.0).
GeoFix fixAt({double east = 0, double north = 0}) {
  const lat = 40.0, lon = -75.0;
  return GeoFix(
    lat + north / 110540,
    lon + east / (111320 * cos(lat * pi / 180)),
  );
}

void main() {
  const library = Place(id: 'library', name: 'Library', kind: 'building', x: 0.5, y: 0.5);

  group('MapProjector (real movement -> campus drawing)', () {
    test('the first fix lands exactly on the starting building', () {
      final p = MapProjector(anchor: const Offset(0.5, 0.5));
      final pos = p.project(fixAt());
      expect(pos.dx, closeTo(0.5, 1e-9));
      expect(pos.dy, closeTo(0.5, 1e-9));
    });

    test('walking east moves the pin right, north moves it up', () {
      final p = MapProjector(anchor: const Offset(0.5, 0.5));
      p.project(fixAt());
      final east = p.project(fixAt(east: 100)); // 100 m of a 400 m wide campus
      expect(east.dx, closeTo(0.75, 0.001));
      expect(east.dy, closeTo(0.5, 0.001));
      final north = p.project(fixAt(north: 100)); // 100 m of a 500 m tall campus
      expect(north.dx, closeTo(0.5, 0.001));
      expect(north.dy, closeTo(0.3, 0.001)); // up = smaller y
    });

    test('the pin is held inside the map when you walk off it', () {
      final p = MapProjector(anchor: const Offset(0.9, 0.1));
      p.project(fixAt());
      final far = p.project(fixAt(east: 5000, north: 5000));
      expect(far.dx, 0.98);
      expect(far.dy, 0.02);
      final other = p.project(fixAt(east: -50000, north: -50000));
      expect(other.dx, 0.02);
      expect(other.dy, 0.98);
    });
  });

  group('SharingController', () {
    late FakeLocationShares repo;
    late FakeTracker tracker;
    late DateTime clock;
    late SharingController controller;

    // Flutter checks for leftover timers BEFORE it runs tear-down code, so each
    // test shuts the controller down itself when it finishes.
    void sharingTest(String name, Future<void> Function(WidgetTester tester) run) {
      testWidgets(name, (tester) async {
        try {
          await run(tester);
        } finally {
          controller.reset();
        }
      });
    }

    setUp(() {
      repo = FakeLocationShares();
      tracker = FakeTracker();
      clock = DateTime.now();
      controller = SharingController(
        repository: repo,
        tracker: tracker,
        now: () => clock,
        minSecondsBetweenUpdates: 4,
      );
      addTearDown(controller.dispose);
    });

    sharingTest('sharing is OFF until started', (tester) async {
      expect(controller.isSharing, isFalse);
      expect(repo.calls, isEmpty);
      expect(tracker.prepareCalls, 0);
    });

    sharingTest('demo: starts at the chosen building, never touches GPS', (tester) async {
      final ok = await controller.start(minutes: 30, untilArrive: false, mode: ShareMode.demo, start: library);
      expect(ok, isTrue);
      expect(controller.isSharing, isTrue);
      expect(controller.current!.x, 0.5);
      expect(repo.calls, ['start:30:ShareMode.demo:false']);
      expect(tracker.prepareCalls, 0); // demo never asks for location permission
    });

    sharingTest('demo: tapping elsewhere moves the pin and tells the server', (tester) async {
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.demo, start: library);
      await controller.moveTo(0.2, 0.3);
      expect(controller.current!.x, 0.2);
      expect(controller.current!.y, 0.3);
      expect(repo.calls.last, 'update');
    });

    sharingTest('stop ends it and tells the server', (tester) async {
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.demo, start: library);
      await controller.stop();
      expect(controller.isSharing, isFalse);
      expect(repo.calls.last, 'stop');
      expect(repo.mine, isNull);
    });

    sharingTest('if the server cannot be reached, Stop keeps sharing ON and says so', (tester) async {
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.demo, start: library);
      repo.stopError = const FriendlyException('Could not stop sharing on the server. Check your connection.');
      await controller.stop();
      expect(controller.isSharing, isTrue); // never claims "off" while contacts can still see it
      expect(controller.error, contains('Could not stop sharing'));
      repo.stopError = null;
      await controller.stop(); // trying again works
      expect(controller.isSharing, isFalse);
    });

    sharingTest('logging out while start() is still waiting cannot switch sharing back on', (tester) async {
      repo.startGate = Completer<void>();
      final starting = controller.start(minutes: 15, untilArrive: false, mode: ShareMode.live, start: library);
      await tester.pump();
      controller.reset(); // log out while the server is still answering
      repo.startGate!.complete();
      final ok = await starting;
      expect(ok, isFalse);
      expect(controller.isSharing, isFalse);
      expect(repo.calls, contains('stop')); // the server row that got created is undone
      tracker.controller.add(fixAt(east: 100)); // and no GPS listener was left running
      await tester.pump();
      expect(repo.calls.where((c) => c == 'update'), isEmpty);
    });

    sharingTest('load() does nothing while already sharing (token refreshes call it often)', (tester) async {
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.live, start: library);
      final before = tracker.controller.hasListener;
      await controller.load();
      await controller.load();
      expect(before, isTrue);
      expect(controller.isSharing, isTrue);
      expect(repo.calls.where((c) => c.startsWith('start')), hasLength(1));
    });

    sharingTest('cannot start twice at once', (tester) async {
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.demo, start: library);
      final again = await controller.start(minutes: 60, untilArrive: false, mode: ShareMode.demo, start: library);
      expect(again, isFalse);
      expect(repo.calls.where((c) => c.startsWith('start')), hasLength(1));
    });

    sharingTest('a server refusal leaves sharing off and explains why', (tester) async {
      repo.startError = const FriendlyException('Could not start sharing. Please try again.');
      final ok = await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.demo, start: library);
      expect(ok, isFalse);
      expect(controller.isSharing, isFalse);
      expect(controller.error, contains('Could not start sharing'));
    });

    sharingTest('live: permission denied means nothing is shared at all', (tester) async {
      tracker.status = TrackerStatus.permissionDenied;
      final ok = await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.live, start: library);
      expect(ok, isFalse);
      expect(controller.isSharing, isFalse);
      expect(controller.error, contains('permission'));
      expect(repo.calls, isEmpty); // the server was never even asked
    });

    sharingTest('live: blocked-forever and location-off give their own advice', (tester) async {
      tracker.status = TrackerStatus.permissionDeniedForever;
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.live, start: library);
      expect(controller.error, contains('settings'));
      tracker.status = TrackerStatus.serviceOff;
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.live, start: library);
      expect(controller.error, contains('location services'));
      expect(repo.calls, isEmpty);
    });

    sharingTest('live: real movement moves the pin; fixes closer than 4 s apart are skipped', (tester) async {
      await controller.start(minutes: 30, untilArrive: false, mode: ShareMode.live, start: library);
      expect(tracker.prepareCalls, 1);

      tracker.controller.add(fixAt()); // first fix = anchor
      await tester.pump();
      expect(controller.current!.x, closeTo(0.5, 1e-6));

      clock = clock.add(const Duration(seconds: 1));
      tracker.controller.add(fixAt(east: 40));
      await tester.pump();
      expect(controller.current!.x, closeTo(0.5, 1e-6)); // too soon, skipped

      clock = clock.add(const Duration(seconds: 10));
      tracker.controller.add(fixAt(east: 100));
      await tester.pump();
      expect(controller.current!.x, closeTo(0.75, 0.001));
      expect(repo.calls.where((c) => c == 'update'), hasLength(2));
    });

    sharingTest('live: tapping the map cannot move a live pin', (tester) async {
      await controller.start(minutes: 30, untilArrive: false, mode: ShareMode.live, start: library);
      await controller.moveTo(0.1, 0.1);
      expect(controller.current!.x, 0.5);
    });

    sharingTest('the timer ends sharing by itself, and tells the server', (tester) async {
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.demo, start: library);
      clock = controller.current!.expiresAt.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(controller.isSharing, isFalse);
      expect(repo.calls, contains('stop'));
    });

    sharingTest('after it ends, live movement can no longer revive it', (tester) async {
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.live, start: library);
      clock = controller.current!.expiresAt.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      final updatesBefore = repo.calls.where((c) => c == 'update').length;
      tracker.controller.add(fixAt(east: 100));
      await tester.pump();
      expect(controller.isSharing, isFalse);
      expect(repo.calls.where((c) => c == 'update').length, updatesBefore);
    });

    sharingTest('if the server says it already ended, we stop too', (tester) async {
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.demo, start: library);
      repo.updateError = const FriendlyException('Sharing has already ended.');
      await controller.moveTo(0.3, 0.3);
      expect(controller.isSharing, isFalse);
    });

    sharingTest('load() picks up a running share, and ignores an expired one', (tester) async {
      repo.mine = LocationShare(
        id: 's0', ownerId: 'me', x: 0.4, y: 0.4, mode: ShareMode.demo, untilArrive: false,
        expiresAt: clock.add(const Duration(minutes: 10)),
      );
      await controller.load();
      expect(controller.isSharing, isTrue);
      controller.reset();

      repo.mine = LocationShare(
        id: 's0', ownerId: 'me', x: 0.4, y: 0.4, mode: ShareMode.demo, untilArrive: false,
        expiresAt: clock.subtract(const Duration(minutes: 1)),
      );
      await controller.load();
      expect(controller.isSharing, isFalse);
    });

    sharingTest('reset() (log out) stops locally without calling the server', (tester) async {
      await controller.start(minutes: 15, untilArrive: false, mode: ShareMode.live, start: library);
      final before = List.of(repo.calls);
      controller.reset();
      expect(controller.isSharing, isFalse);
      expect(repo.calls, before);
      tracker.controller.add(fixAt(east: 100)); // tracking is cancelled too
      await tester.pump();
      expect(repo.calls, before);
    });
  });
}
