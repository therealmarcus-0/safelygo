import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/services/app_services.dart';

import 'fakes.dart';

const staffProfile = Profile(id: 's1', fullName: 'Carol Cruz', role: 'staff');

ReportDetails detailsFor(String id, {String name = 'Alice Adams', String text = 'Bike stolen from the rack', String? photo}) =>
    ReportDetails(
      reportId: id,
      reporterId: 'u1',
      reporterName: name,
      description: text,
      occurredAt: DateTime(2026, 12, 24, 9, 30),
      photoPath: photo,
    );

Future<void> openStaffBoard(WidgetTester tester, AppServices services) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SafelyGoApp(services: services));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Security').last);
  await tester.pumpAndSettle();
}

void main() {
  final reports = [
    makeReport('r1', ReportCategory.theft, 'library', ReportStatus.newReport),
    makeReport('r2', ReportCategory.medical, 'chapel', ReportStatus.inProgress),
    makeReport('r3', ReportCategory.vandalism, 'library', ReportStatus.resolved),
  ];

  AppServices staffServices({FakeStaffReports? staff, FakeReports? fakeReports}) {
    final r = fakeReports ?? FakeReports(reports);
    final s = staff ??
        FakeStaffReports(r, {
          'r1': detailsFor('r1', photo: 'u1/r1'),
          'r2': detailsFor('r2', name: 'Bob Brown', text: 'Someone fainted'),
          'r3': detailsFor('r3', text: 'Graffiti'),
        });
    return buildServices(reports: r, staff: s, profile: staffProfile);
  }

  testWidgets('staff see tabs with counts and each report with who sent it and what they wrote', (tester) async {
    await openStaffBoard(tester, staffServices());
    expect(find.text('New (1)'), findsOneWidget);
    expect(find.text('In Progress (1)'), findsOneWidget);
    expect(find.text('Resolved (1)'), findsOneWidget);

    // The New tab is open first.
    expect(find.text('Theft'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Bike stolen from the rack'), findsOneWidget);
    expect(find.text('From Alice Adams'), findsOneWidget);
    expect(find.text(' photo'), findsOneWidget); // has a photo

    await tester.tap(find.textContaining('In Progress ('));
    await tester.pumpAndSettle();
    expect(find.text('Someone fainted'), findsOneWidget);
    expect(find.text('From Bob Brown'), findsOneWidget);
  });

  testWidgets('students never get the staff board', (tester) async {
    await openStaffBoard(tester, buildServices()); // default profile is a student
    expect(find.textContaining('New ('), findsNothing);
    expect(find.text('From Alice Adams'), findsNothing);
    expect(find.text('Call Campus Safety Dispatch'), findsOneWidget);
  });

  testWidgets('opening a report shows everything, including the photo', (tester) async {
    final staff = FakeStaffReports(FakeReports(reports), {'r1': detailsFor('r1', photo: 'u1/r1')})
      ..photo = tinyPhoto.bytes;
    await openStaffBoard(tester, staffServices(staff: staff, fakeReports: staff.reports));
    await tester.tap(find.byKey(const Key('staff-card-r1')));
    await tester.pumpAndSettle();
    expect(find.text('Sent by'), findsOneWidget);
    expect(find.text('Alice Adams'), findsOneWidget);
    expect(find.text('What they wrote'), findsOneWidget);
    expect(find.text('Bike stolen from the rack'), findsOneWidget);
    expect(staff.calls, contains('photo:u1/r1'));
    expect(find.byKey(const Key('report-photo')), findsOneWidget);
  });

  testWidgets('staff can move a report New -> In Progress -> Resolved and the board follows', (tester) async {
    final r = FakeReports(reports);
    final staff = FakeStaffReports(r, {'r1': detailsFor('r1')});
    await openStaffBoard(tester, staffServices(staff: staff, fakeReports: r));

    await tester.tap(find.byKey(const Key('staff-card-r1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In Progress').first);
    await tester.pumpAndSettle();
    expect(staff.calls, contains('status:r1:in_progress'));

    await tester.tap(find.text('Resolved').first);
    await tester.pumpAndSettle();
    expect(staff.calls, contains('status:r1:resolved'));

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('New (0)'), findsOneWidget); // the board moved the card
    expect(find.text('Resolved (2)'), findsOneWidget);
  });

  testWidgets('if the database refuses a status change, staff are told and nothing moves', (tester) async {
    final r = FakeReports(reports);
    final staff = FakeStaffReports(r, {'r1': detailsFor('r1')})
      ..statusError = const FriendlyException('You are not allowed to change this report.');
    await openStaffBoard(tester, staffServices(staff: staff, fakeReports: r));
    await tester.tap(find.byKey(const Key('staff-card-r1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resolved').first);
    await tester.pumpAndSettle();
    expect(find.text('You are not allowed to change this report.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('New (1)'), findsOneWidget);
  });

  testWidgets('an empty tab says so', (tester) async {
    final r = FakeReports([makeReport('r1', ReportCategory.theft, 'library', ReportStatus.newReport)]);
    await openStaffBoard(tester, staffServices(fakeReports: r, staff: FakeStaffReports(r, {'r1': detailsFor('r1')})));
    await tester.tap(find.textContaining('Resolved ('));
    await tester.pumpAndSettle();
    expect(find.text('No resolved reports.'), findsOneWidget);
  });
}
