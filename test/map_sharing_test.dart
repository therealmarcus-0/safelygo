import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/services/app_services.dart';

import 'fakes.dart';

Future<void> openMap(WidgetTester tester, AppServices services) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SafelyGoApp(services: services));
  await tester.pumpAndSettle();
}

LocationShare shareOf(String owner, {double x = 0.3, double y = 0.4, ShareMode mode = ShareMode.live, Duration left = const Duration(minutes: 20)}) =>
    LocationShare(
      id: 'share-$owner', ownerId: owner, x: x, y: y, mode: mode, untilArrive: false,
      expiresAt: DateTime.now().add(left),
    );

const library = Place(id: 'library', name: 'Library', kind: 'building', x: 0.5, y: 0.5);

/// The map drawing's rectangle on screen (the campus drawing has the key 'campus-canvas').
Rect canvasRect(WidgetTester tester) => tester.getRect(find.byKey(const Key('campus-canvas')));

Offset at(WidgetTester tester, double x, double y) {
  final r = canvasRect(tester);
  return r.topLeft + Offset(r.width * x, r.height * y);
}

void main() {
  testWidgets('a contact who is sharing shows up with their name; a demo share is labelled DEMO', (tester) async {
    final shares = FakeLocationShares();
    final trusted = FakeTrustedContacts([
      const ContactLink(id: 'a', personId: 'u2', personName: 'Bob Brown', direction: ContactDirection.theyShareWithMe, accepted: true),
      const ContactLink(id: 'b', personId: 'u3', personName: 'Erin Estes', direction: ContactDirection.theyShareWithMe, accepted: true),
    ]);
    await openMap(tester, buildServices(shares: shares, trusted: trusted));
    expect(find.byKey(const Key('person-u2')), findsNothing);

    shares.pushOthers([shareOf('u2'), shareOf('u3', mode: ShareMode.demo)]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('person-u2')), findsOneWidget);
    expect(find.text('Bob Brown'), findsOneWidget);
    expect(find.text('Erin Estes (DEMO)'), findsOneWidget);

    shares.pushOthers([]); // also lets the expiry timer finish
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('person-u2')), findsNothing);
  });

  const bob = ContactLink(id: 'a', personId: 'u2', personName: 'Bob Brown', direction: ContactDirection.theyShareWithMe, accepted: true);

  testWidgets('a share that has run out disappears from the map on time', (tester) async {
    final shares = FakeLocationShares();
    await openMap(tester, buildServices(shares: shares, trusted: FakeTrustedContacts([bob])));
    shares.pushOthers([shareOf('u2', left: const Duration(milliseconds: 600))]);
    await tester.pump(); // the event hops through two async streams,
    await tester.pump(); // so it takes two pumps to arrive
    expect(find.byKey(const Key('person-u2')), findsOneWidget);

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900))); // real time passes
    await tester.pump(const Duration(seconds: 3)); // the one-off expiry timer fires
    expect(find.byKey(const Key('person-u2')), findsNothing);
  });

  testWidgets('an already-expired share from the server is never drawn', (tester) async {
    final shares = FakeLocationShares();
    await openMap(tester, buildServices(shares: shares));
    shares.pushOthers([shareOf('u2', left: const Duration(minutes: -1))]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('person-u2')), findsNothing);
  });

  testWidgets('a person who is NOT (or no longer) an accepted contact is never drawn', (tester) async {
    final shares = FakeLocationShares();
    final trusted = FakeTrustedContacts([bob]);
    await openMap(tester, buildServices(shares: shares, trusted: trusted));

    shares.pushOthers([shareOf('u2'), shareOf('stranger')]);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('person-u2')), findsOneWidget);
    expect(find.byKey(const Key('person-stranger')), findsNothing); // not a contact

    // Bob is removed as a contact. No live event arrives, but the next
    // 30 second check of the contact list makes his frozen pin vanish.
    trusted.links.clear();
    await tester.pump(const Duration(seconds: 31));
    await tester.pump();
    expect(find.byKey(const Key('person-u2')), findsNothing);

    shares.pushOthers([]);
    await tester.pumpAndSettle();
  });

  testWidgets('not sharing: no pin of mine, no demo hint', (tester) async {
    await openMap(tester, buildServices());
    expect(find.byKey(const Key('my-pin')), findsNothing);
    expect(find.textContaining('DEMO'), findsNothing);
  });

  testWidgets('demo sharing: my pin appears; tapping the grass moves it; tapping a building snaps to it', (tester) async {
    final shares = FakeLocationShares();
    final services = buildServices(shares: shares);
    await openMap(tester, services);
    await services.sharing.start(minutes: 30, untilArrive: false, mode: ShareMode.demo, start: library);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my-pin')), findsOneWidget);
    expect(find.text('DEMO: tap the map to move your pin'), findsOneWidget);

    await tester.tapAt(at(tester, 0.2, 0.9)); // open grass
    await tester.pumpAndSettle();
    expect(services.sharing.current!.x, closeTo(0.2, 0.01));
    expect(services.sharing.current!.y, closeTo(0.9, 0.01));
    expect(shares.mine!.x, closeTo(0.2, 0.01)); // the server copy moved too

    await tester.tapAt(at(tester, 0.2, 0.3)); // the Chapel
    await tester.pumpAndSettle();
    expect(services.sharing.current!.x, 0.2); // snapped to the building's centre
    expect(services.sharing.current!.y, 0.3);

    services.sharing.reset();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my-pin')), findsNothing);
  });

  testWidgets('demo sharing: hold the pin and drag it', (tester) async {
    final shares = FakeLocationShares();
    final services = buildServices(shares: shares);
    await openMap(tester, services);
    await services.sharing.start(minutes: 30, untilArrive: false, mode: ShareMode.demo, start: library);
    await tester.pumpAndSettle();
    final before = services.sharing.current!;

    final gesture = await tester.startGesture(tester.getCenter(find.byKey(const Key('my-pin'))).translate(0, -10));
    await tester.pump(const Duration(milliseconds: 700)); // the "hold"
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final after = services.sharing.current!;
    expect(after.x, greaterThan(before.x + 0.05)); // moved right by about 40 / 400
    expect(after.y, closeTo(before.y, 0.02));
    expect(shares.calls.where((c) => c == 'update'), isNotEmpty);

    services.sharing.reset();
    await tester.pumpAndSettle();
  });

  testWidgets('live sharing: tapping the map does NOT move my pin', (tester) async {
    final shares = FakeLocationShares();
    final services = buildServices(shares: shares);
    await openMap(tester, services);
    await services.sharing.start(minutes: 30, untilArrive: false, mode: ShareMode.live, start: library);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my-pin')), findsOneWidget);
    expect(find.textContaining('DEMO: tap'), findsNothing);

    await tester.tapAt(at(tester, 0.2, 0.9));
    await tester.pumpAndSettle();
    expect(services.sharing.current!.x, 0.5);
    expect(shares.calls.where((c) => c == 'update'), isEmpty);

    services.sharing.reset();
    await tester.pumpAndSettle();
  });
}
