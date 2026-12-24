import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/data/phone_launcher.dart';
import 'package:safelygo/services/app_services.dart';

import 'fakes.dart';

Future<void> openSecurityTab(WidgetTester tester, AppServices services) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SafelyGoApp(services: services));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Security').last); // the bottom tab
  await tester.pumpAndSettle();
}

void main() {
  test('only fake 555-01xx numbers pass the app-side guard', () {
    expect(isFakeNumber('555-0100'), isTrue);
    expect(isFakeNumber('555-0199'), isTrue);
    expect(isFakeNumber('911'), isFalse);
    expect(isFakeNumber('555-0200'), isFalse);
    expect(isFakeNumber('555-01000'), isFalse); // extra digit
    expect(isFakeNumber('x555-0100'), isFalse);
    expect(isFakeNumber('212-555-0123'), isFalse);
    expect(isFakeNumber(''), isFalse);
  });

  testWidgets('students see the call button, the directory and the demo-number warning', (tester) async {
    await openSecurityTab(tester, buildServices());
    expect(find.text('Call Campus Safety Dispatch'), findsOneWidget);
    expect(find.text('Emergency contacts'), findsOneWidget);
    expect(find.textContaining('555-0100'), findsOneWidget);
    expect(find.textContaining('555-0102'), findsOneWidget);
    expect(find.textContaining('numbers are fake'), findsOneWidget);
  });

  testWidgets('the big button and each row dial the right number', (tester) async {
    final dialed = <String>[];
    await openSecurityTab(tester, buildServices(dialed: dialed));
    await tester.tap(find.byKey(const Key('call-first')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Call Health Center'));
    await tester.pumpAndSettle();
    expect(dialed, ['555-0100', '555-0102']);
  });

  testWidgets('if the phone app cannot open, the student is told', (tester) async {
    final services = buildServices(dialSucceeds: false);
    await openSecurityTab(tester, services);
    await tester.tap(find.byKey(const Key('call-first')));
    await tester.pump();
    expect(find.textContaining('Could not open the phone app'), findsOneWidget);
  });

  testWidgets('the real launcher refuses a real number even if one got into the data', (tester) async {
    expect(await openDialer('911'), isFalse);
    expect(await openDialer('555-0200'), isFalse);
  });

  testWidgets('staff do not get the student view', (tester) async {
    await openSecurityTab(
      tester,
      buildServices(profile: const Profile(id: 's1', fullName: 'Carol Cruz', role: 'staff')),
    );
    expect(find.text('Call Campus Safety Dispatch'), findsNothing);
    expect(find.textContaining('New ('), findsOneWidget); // the staff board's tabs
  });

  testWidgets('an empty directory says so instead of crashing', (tester) async {
    await openSecurityTab(tester, buildServices(emergencyContacts: const []));
    expect(find.textContaining('No emergency contacts'), findsOneWidget);
  });
}
