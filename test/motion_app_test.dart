// The whole app with motion ON (the other tests run with "Remove animations" on).
// This catches errors that only show up while things are moving: the entrance
// animations, pin pop-ins, rolling numbers, the glowing buttons, the ambient clock.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';

import 'fakes.dart';

void main() {
  Report report(String id, ReportCategory c, String place, ReportStatus s) =>
      makeReport(id, c, place, s);

  Future<void> run(WidgetTester tester, Duration total) async {
    // Step through time in small bites, like frames, so every animation gets to run.
    for (var t = Duration.zero; t < total; t += const Duration(milliseconds: 100)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('every tab runs smoothly with motion on, and sharing shows a rolling countdown', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final reports = FakeReports([
      report('1', ReportCategory.theft, 'library', ReportStatus.newReport),
      report('2', ReportCategory.medical, 'chapel', ReportStatus.inProgress),
    ]);
    final services = buildServices(reports: reports);
    await tester.pumpWidget(SafelyGoApp(services: services));
    await run(tester, const Duration(seconds: 3));
    expect(find.byKey(const Key('pin-1')), findsOneWidget); // pins pop in and stay

    // A new report arrives: the pill's numbers roll and a new pin pops in.
    reports.push([...reports.current, report('3', ReportCategory.vandalism, 'library', ReportStatus.newReport)]);
    await run(tester, const Duration(seconds: 2));
    expect(find.byKey(const Key('pin-3')), findsOneWidget);

    // Switch tabs: each one fades in and its cards slide in.
    for (final tab in ['Reports', 'Security', 'Settings', 'Map']) {
      await tester.tap(find.text(tab).last);
      await run(tester, const Duration(seconds: 2));
    }

    // Open a glass sheet by tapping the library, and close it again.
    await tester.tapAt(tester.getCenter(find.byKey(const Key('campus-canvas'))));
    await run(tester, const Duration(seconds: 1));
    expect(find.text('Central library on the main quad'), findsOneWidget);
    await tester.tapAt(const Offset(200, 40)); // the dimmed area above the sheet
    await run(tester, const Duration(seconds: 1));

    // Sharing on: the countdown ticks and the ring drains.
    await services.sharing.start(
      minutes: 15,
      untilArrive: false,
      mode: ShareMode.demo,
      start: const Place(id: 'library', name: 'Library', kind: 'building', x: 0.5, y: 0.5),
    );
    await tester.tap(find.text('Security').last);
    await run(tester, const Duration(seconds: 3));
    expect(find.text('remaining'), findsOneWidget);
    expect(find.textContaining('left'), findsOneWidget);
    await run(tester, const Duration(seconds: 5)); // five more seconds of digits rolling
    expect(tester.takeException(), isNull);

    await services.sharing.stop();
    await tester.pumpWidget(const SizedBox()); // tear everything down (stops the clock and timers)
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the login screen animates in with motion on', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(SafelyGoApp(services: buildServices(auth: FakeAuth())));
    await run(tester, const Duration(seconds: 2));
    expect(find.text('Continue with student email'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
