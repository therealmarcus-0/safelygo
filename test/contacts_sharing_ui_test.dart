import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/data/position_tracker.dart';
import 'package:safelygo/services/app_services.dart';
import 'package:safelygo/services/auth_service.dart';

import 'fakes.dart';

Future<void> openSecurityTab(WidgetTester tester, AppServices services) async {
  tester.view.physicalSize = const Size(800, 4000); // tall, so the whole list is built
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SafelyGoApp(services: services));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Security').last);
  await tester.pumpAndSettle();
}

const incoming = ContactLink(
  id: 'req1',
  personId: 'u3',
  personName: 'Dave Diaz',
  direction: ContactDirection.theyShareWithMe,
  accepted: false,
);

const sharingWithMe = ContactLink(
  id: 'l9',
  personId: 'u4',
  personName: 'Erin Estes',
  direction: ContactDirection.theyShareWithMe,
  accepted: true,
);

Future<void> pickBuilding(WidgetTester tester, String name) async {
  await tester.tap(find.text('Building you are in now'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  group('trusted contacts', () {
    testWidgets('lists who can see me, who shares with me, and incoming requests', (tester) async {
      final trusted = FakeTrustedContacts([testPerson, sharingWithMe, incoming]);
      await openSecurityTab(tester, buildServices(trusted: trusted));
      expect(find.text('People who can see me when I share'), findsOneWidget);
      expect(find.text('Bob Brown'), findsOneWidget);
      expect(find.text('People sharing with me'), findsOneWidget);
      expect(find.text('Erin Estes'), findsOneWidget);
      expect(find.text('Requests for you'), findsOneWidget);
      expect(find.text('Dave Diaz'), findsOneWidget);
    });

    testWidgets('accepting a request moves that person to "sharing with me"', (tester) async {
      final trusted = FakeTrustedContacts([incoming]);
      await openSecurityTab(tester, buildServices(trusted: trusted));
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      expect(trusted.calls, ['accept:req1']);
      expect(find.text('Requests for you'), findsNothing);
      expect(find.text('People sharing with me'), findsOneWidget);
      expect(find.text('Dave Diaz'), findsOneWidget);
    });

    testWidgets('declining a request removes it', (tester) async {
      final trusted = FakeTrustedContacts([incoming]);
      await openSecurityTab(tester, buildServices(trusted: trusted));
      await tester.tap(find.text('Decline'));
      await tester.pumpAndSettle();
      expect(trusted.calls, ['remove:req1']);
      expect(find.text('Dave Diaz'), findsNothing);
    });

    testWidgets('removing a contact asks the server to remove that link', (tester) async {
      final trusted = FakeTrustedContacts([testPerson]);
      await openSecurityTab(tester, buildServices(trusted: trusted));
      await tester.tap(find.byTooltip('Remove Bob Brown'));
      await tester.pumpAndSettle();
      expect(trusted.calls, ['remove:l1']);
      expect(find.text('Bob Brown'), findsNothing);
    });

    testWidgets('adding by email: bad email is caught, good email sends a trimmed request', (tester) async {
      final trusted = FakeTrustedContacts();
      await openSecurityTab(tester, buildServices(trusted: trusted));

      await tester.enterText(find.byKey(const Key('contact-email')), 'nope');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('That does not look like an email'), findsOneWidget);
      expect(trusted.calls, isEmpty);

      await tester.enterText(find.byKey(const Key('contact-email')), '  bob@example.test ');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(trusted.calls, ['request:bob@example.test']);
      // The reply is the server's neutral text: it never says whether the email exists.
      expect(find.textContaining('If that email belongs to a SafelyGo account'), findsOneWidget);
    });

    testWidgets('a rate-limit error from the server is shown', (tester) async {
      final trusted = FakeTrustedContacts()..error = const FriendlyException('Too many requests. Please try again later');
      await openSecurityTab(tester, buildServices(trusted: trusted));
      await tester.enterText(find.byKey(const Key('contact-email')), 'bob@example.test');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Too many requests. Please try again later'), findsOneWidget);
    });
  });

  group('location sharing card', () {
    testWidgets('starts OFF and says so', (tester) async {
      final shares = FakeLocationShares();
      await openSecurityTab(tester, buildServices(shares: shares));
      expect(find.textContaining('Sharing is off'), findsOneWidget);
      expect(find.text('Start sharing'), findsOneWidget);
      expect(shares.calls, isEmpty);
    });

    testWidgets('offers exactly the five timer choices', (tester) async {
      await openSecurityTab(tester, buildServices());
      for (final label in ['15 min', '30 min', '1 hour', '2 hours', 'Until I arrive']) {
        expect(find.widgetWithText(ChoiceChip, label), findsOneWidget, reason: label);
      }
    });

    testWidgets('will not start without choosing a building', (tester) async {
      final shares = FakeLocationShares();
      await openSecurityTab(tester, buildServices(shares: shares));
      await tester.tap(find.text('Start sharing'));
      await tester.pumpAndSettle();
      expect(find.text('Pick the building you are in right now.'), findsOneWidget);
      expect(shares.calls, isEmpty);
    });

    testWidgets('will not start when nobody has accepted yet', (tester) async {
      final shares = FakeLocationShares();
      await openSecurityTab(tester, buildServices(shares: shares, trusted: FakeTrustedContacts([incoming])));
      await pickBuilding(tester, 'Library');
      await tester.tap(find.text('Start sharing'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No one can see you yet'), findsOneWidget);
      expect(shares.calls, isEmpty);
    });

    testWidgets('demo share: start, see it is ON with a countdown, stop', (tester) async {
      final shares = FakeLocationShares();
      await openSecurityTab(tester, buildServices(shares: shares));
      await pickBuilding(tester, 'Library');
      await tester.tap(find.widgetWithText(ChoiceChip, '15 min'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start sharing'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(shares.calls, ['start:15:ShareMode.demo:false']);
      expect(find.text('Sharing is ON (Demo)'), findsOneWidget);
      expect(find.textContaining('left'), findsOneWidget);
      expect(find.text('Stop sharing'), findsOneWidget);

      await tester.tap(find.byKey(const Key('stop-sharing')));
      await tester.pumpAndSettle();
      expect(shares.calls.last, 'stop');
      expect(find.textContaining('Sharing is off'), findsOneWidget);
    });

    testWidgets('"Until I arrive" sends the 2 hour cap and offers an "I\'ve arrived" button', (tester) async {
      final shares = FakeLocationShares();
      await openSecurityTab(tester, buildServices(shares: shares));
      await pickBuilding(tester, 'Chapel');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Until I arrive'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start sharing'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(shares.calls, ['start:120:ShareMode.demo:true']);
      expect(find.text("I've arrived: stop sharing"), findsOneWidget);
      await tester.tap(find.byKey(const Key('stop-sharing')));
      await tester.pumpAndSettle();
    });

    testWidgets('live mode with location permission denied shares nothing and explains', (tester) async {
      final shares = FakeLocationShares();
      final tracker = FakeTracker()..status = TrackerStatus.permissionDenied;
      await openSecurityTab(tester, buildServices(shares: shares, tracker: tracker));
      await tester.tap(find.text('Live'));
      await tester.pumpAndSettle();
      await pickBuilding(tester, 'Library');
      await tester.tap(find.text('Start sharing'));
      await tester.pumpAndSettle();
      expect(find.textContaining('needs location permission'), findsOneWidget);
      expect(find.textContaining('Sharing is off'), findsOneWidget);
      expect(shares.calls, isEmpty);
    });
  });

  testWidgets('logging out while sharing stops the share first', (tester) async {
    final shares = FakeLocationShares();
    final auth = FakeAuth(status: AuthStatus.signedIn);
    final services = buildServices(shares: shares, auth: auth);
    await openSecurityTab(tester, services);
    await pickBuilding(tester, 'Library');
    await tester.tap(find.text('Start sharing'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(services.sharing.isSharing, isTrue);

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(shares.calls.last, 'stop'); // the server was told to end it
    expect(shares.mine, isNull);
    expect(auth.calls, contains('signOut'));
    expect(services.sharing.isSharing, isFalse);
  });

  testWidgets('logging out when Stop cannot reach the server asks first', (tester) async {
    final shares = FakeLocationShares();
    final auth = FakeAuth(status: AuthStatus.signedIn);
    final services = buildServices(shares: shares, auth: auth);
    await openSecurityTab(tester, services);
    await pickBuilding(tester, 'Library');
    await tester.tap(find.text('Start sharing'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    shares.stopError = const FriendlyException('Could not stop sharing on the server. Check your connection.');

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Could not stop sharing'), findsOneWidget);
    expect(auth.calls, isNot(contains('signOut')));

    await tester.tap(find.text('Stay logged in'));
    await tester.pumpAndSettle();
    expect(auth.calls, isNot(contains('signOut')));
    expect(services.sharing.isSharing, isTrue);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out anyway'));
    await tester.pumpAndSettle();
    expect(auth.calls, contains('signOut'));
    expect(services.sharing.isSharing, isFalse); // stopped on this phone too
  });
}
