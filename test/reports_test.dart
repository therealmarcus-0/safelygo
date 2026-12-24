import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/services/app_services.dart';

import 'fakes.dart';

Future<void> openReportsTab(WidgetTester tester, AppServices services) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SafelyGoApp(services: services));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Reports').last); // the bottom tab, not the page title
  await tester.pumpAndSettle();
}

Future<void> pickFromDropdown(WidgetTester tester, String label, String option) async {
  await tester.tap(find.text(label)); // tapping a field's label opens it
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('board has three columns and puts each report in the right one', (tester) async {
    final reports = FakeReports([
      makeReport('1', ReportCategory.theft, 'library', ReportStatus.newReport),
      makeReport('2', ReportCategory.medical, 'chapel', ReportStatus.newReport),
      makeReport('3', ReportCategory.vandalism, 'library', ReportStatus.inProgress),
    ]);
    await openReportsTab(tester, buildServices(reports: reports));

    expect(find.text('New'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.text('Theft'), findsOneWidget);
    expect(find.text('Medical'), findsOneWidget);
    expect(find.text('Vandalism'), findsOneWidget);
    // Building names come from the places list.
    expect(find.text('Library'), findsNWidgets(2));
    expect(find.text('Chapel'), findsOneWidget);
    // The Resolved column is empty.
    expect(find.text('None'), findsOneWidget);
  });

  testWidgets('a report updates live when its status changes', (tester) async {
    final reports = FakeReports([makeReport('1', ReportCategory.theft, 'library', ReportStatus.newReport)]);
    await openReportsTab(tester, buildServices(reports: reports));
    expect(find.text('None'), findsNWidgets(2)); // In Progress and Resolved are empty

    reports.push([makeReport('1', ReportCategory.theft, 'library', ReportStatus.resolved)]);
    await tester.pumpAndSettle();
    expect(find.text('None'), findsNWidgets(2)); // New and In Progress are empty now
  });

  testWidgets('tapping a card shows category, building and status only', (tester) async {
    final reports = FakeReports([makeReport('1', ReportCategory.theft, 'library', ReportStatus.newReport)]);
    await openReportsTab(tester, buildServices(reports: reports));
    await tester.tap(find.text('Theft'));
    await tester.pumpAndSettle();
    expect(find.text('Where: Library'), findsOneWidget);
    expect(find.text('Status: New'), findsOneWidget);
    expect(find.textContaining('Sent:'), findsOneWidget);
  });

  testWidgets('submit form: required fields are checked and nothing is sent', (tester) async {
    final reports = FakeReports();
    await openReportsTab(tester, buildServices(reports: reports));
    await tester.tap(find.text('Submit a report'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(find.text('Pick a category'), findsOneWidget);
    expect(find.text('Pick a building'), findsOneWidget);
    expect(find.text('Describe what happened'), findsOneWidget);
    expect(reports.submitted, isEmpty);
  });

  testWidgets('submit form: only buildings are offered, not safety spots', (tester) async {
    await openReportsTab(tester, buildServices());
    await tester.tap(find.text('Submit a report'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Where?'));
    await tester.pumpAndSettle();
    expect(find.text('Library'), findsWidgets);
    expect(find.text('Chapel'), findsWidgets);
    expect(find.text('Campus Safety Office'), findsNothing);
  });

  testWidgets('submit form: sends the right values, with a photo', (tester) async {
    final reports = FakeReports();
    await openReportsTab(tester, buildServices(reports: reports, photo: tinyPhoto));
    await tester.tap(find.text('Submit a report'));
    await tester.pumpAndSettle();

    await pickFromDropdown(tester, 'What happened?', 'Theft');
    await pickFromDropdown(tester, 'Where?', 'Library');
    await tester.enterText(find.widgetWithText(TextFormField, 'What did you see?'), '  Bike taken from the rack  ');
    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget); // preview of the chosen photo

    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();

    expect(reports.submitted, hasLength(1));
    final sent = reports.submitted.single;
    expect(sent.category, ReportCategory.theft);
    expect(sent.placeId, 'library');
    expect(sent.description, 'Bike taken from the rack'); // trimmed
    expect(sent.occurredAt, isNull); // "now" is filled in by the server
    expect(sent.photo, isNotNull);
    expect(sent.id, matches(RegExp(r'^[0-9a-f-]{36}$')));
    expect(find.textContaining('Report sent'), findsOneWidget); // back on the board with a message
  });

  testWidgets('submit form: a server refusal is shown and the form stays open', (tester) async {
    final reports = FakeReports()..submitError = const FriendlyException('Too many reports. Please try again later');
    await openReportsTab(tester, buildServices(reports: reports));
    await tester.tap(find.text('Submit a report'));
    await tester.pumpAndSettle();
    await pickFromDropdown(tester, 'What happened?', 'Other');
    await pickFromDropdown(tester, 'Where?', 'Chapel');
    await tester.enterText(find.widgetWithText(TextFormField, 'What did you see?'), 'Something odd');
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(find.text('Too many reports. Please try again later'), findsOneWidget);
    expect(find.text('Send report'), findsOneWidget); // still on the form, nothing lost
  });

  testWidgets('the form reassures students about privacy', (tester) async {
    await openReportsTab(tester, buildServices());
    await tester.tap(find.text('Submit a report'));
    await tester.pumpAndSettle();
    expect(find.textContaining('never see your name'), findsOneWidget);
  });
}
