import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/screens/map/map_screen.dart' show canvasSizeFor;
import 'package:safelygo/services/app_services.dart';

import 'fakes.dart';

Future<void> openMap(WidgetTester tester, AppServices services) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SafelyGoApp(services: services));
  await tester.pumpAndSettle(); // the Map tab is the first tab
}

Matrix4 viewMatrix(WidgetTester tester) =>
    tester.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!.value;

void main() {
  final reports = [
    makeReport('r1', ReportCategory.theft, 'library', ReportStatus.newReport),
    makeReport('r2', ReportCategory.medical, 'chapel', ReportStatus.inProgress),
    makeReport('r3', ReportCategory.vandalism, 'chapel', ReportStatus.resolved),
  ];

  testWidgets('shows a pin for each open report; resolved ones are hidden in Normal mode', (tester) async {
    await openMap(tester, buildServices(reports: FakeReports(reports)));
    expect(find.byKey(const Key('pin-r1')), findsOneWidget);
    expect(find.byKey(const Key('pin-r2')), findsOneWidget);
    expect(find.byKey(const Key('pin-r3')), findsNothing);
  });

  testWidgets('tapping a pin shows its category and status', (tester) async {
    await openMap(tester, buildServices(reports: FakeReports(reports)));
    await tester.tap(find.byKey(const Key('pin-r1')));
    await tester.pumpAndSettle();
    expect(find.text('Theft'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Where: Library'), findsOneWidget);
  });

  testWidgets('Security mode adds safety spots and resolved reports; Normal hides them again', (tester) async {
    await openMap(tester, buildServices(reports: FakeReports(reports)));
    expect(find.byKey(const Key('spot-safety_office')), findsNothing);

    await tester.tap(find.byTooltip('Security mode'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('spot-safety_office')), findsOneWidget);
    expect(find.byKey(const Key('spot-blue_light_1')), findsOneWidget);
    expect(find.byKey(const Key('pin-r3')), findsOneWidget); // resolved shows now

    await tester.tap(find.byTooltip('Normal mode'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('spot-safety_office')), findsNothing);
    expect(find.byKey(const Key('pin-r3')), findsNothing);
  });

  testWidgets('tapping a safety spot shows what it is', (tester) async {
    await openMap(tester, buildServices(reports: FakeReports()));
    await tester.tap(find.byTooltip('Security mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('spot-safety_office')));
    await tester.pumpAndSettle();
    expect(find.text('Campus Safety Office'), findsOneWidget);
    expect(find.text('Staffed day and night'), findsOneWidget);
  });

  testWidgets('search finds buildings, zooms to the pick, and the chip resets the view', (tester) async {
    await openMap(tester, buildServices(reports: FakeReports()));
    expect(viewMatrix(tester).getMaxScaleOnAxis(), 1.0);

    await tester.tap(find.byKey(const Key('search-collapsed')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'chap');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('result-chapel')), findsOneWidget);
    expect(find.byKey(const Key('result-library')), findsNothing); // filtered out

    await tester.tap(find.byKey(const Key('result-chapel')));
    await tester.pumpAndSettle();
    expect(viewMatrix(tester).getMaxScaleOnAxis(), greaterThan(2)); // zoomed in
    expect(find.byKey(const Key('search-collapsed')), findsOneWidget); // panel collapsed again
    expect(find.widgetWithText(InputChip, 'Chapel'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear and reset the view'));
    await tester.pumpAndSettle();
    expect(viewMatrix(tester).getMaxScaleOnAxis(), 1.0);
    expect(find.byType(InputChip), findsNothing);
  });

  testWidgets('searching for nonsense says so, and a safety spot can be found too', (tester) async {
    await openMap(tester, buildServices(reports: FakeReports()));
    await tester.tap(find.byKey(const Key('search-collapsed')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.text('Nothing found'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'blue light');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('result-blue_light_1')), findsOneWidget);
  });

  testWidgets('tapping a building lists its open reports', (tester) async {
    await openMap(tester, buildServices(reports: FakeReports(reports)));
    // The library is at the middle of the map drawing.
    await tester.tapAt(tester.getCenter(find.byKey(const Key('campus-canvas'))));
    await tester.pumpAndSettle();
    expect(find.text('Central library on the main quad'), findsOneWidget);
    expect(find.text('1 open report'), findsOneWidget);
  });

  testWidgets('more than 6 reports in a building shows a +N pin that opens the list', (tester) async {
    final many = [for (var i = 0; i < 9; i++) makeReport('m$i', ReportCategory.theft, 'chapel', ReportStatus.newReport)];
    await openMap(tester, buildServices(reports: FakeReports(many)));
    expect(find.byKey(const Key('pin-more-chapel')), findsOneWidget);
    expect(find.text('+4'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pin-more-chapel')));
    await tester.pumpAndSettle();
    expect(find.text('9 open reports'), findsOneWidget);
  });

  testWidgets('a new report appears on the map live', (tester) async {
    final fake = FakeReports();
    await openMap(tester, buildServices(reports: fake));
    expect(find.byKey(const Key('pin-live')), findsNothing);
    fake.push([makeReport('live', ReportCategory.harassment, 'library', ReportStatus.newReport)]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pin-live')), findsOneWidget);
  });

  testWidgets('canvasSizeFor fits the drawing inside any screen shape', (tester) async {
    // (the function lives in map_screen.dart and is also used for zooming)
    expect(canvasSizeFor(const Size(400, 900)).width, 400); // tall phone: width limited
    expect(canvasSizeFor(const Size(900, 400)).height, closeTo(400, 0.001)); // wide: height limited
  });
}
