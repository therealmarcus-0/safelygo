// DEV-ONLY: draws the app's screens to PNG pictures so the look can be checked
// without a phone. Run:   flutter test tool/snapshots_test.dart
// Pictures land in build/snapshots/ (never committed). Real Roboto and icon
// fonts are loaded from the Flutter SDK so text looks like it does on a phone.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/services/app_services.dart';

import '../test/fakes.dart';
import 'sample_services.dart';

Future<void> _loadFonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(File('$dir/$f').readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await loader.load();
  }

  await load('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Light.ttf']);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shot(
    WidgetTester tester,
    String name,
    AppServices services, {
    Future<void> Function()? then,
    Size size = const Size(400, 860),
  }) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2.0;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: SafelyGoApp(services: services)));
    await tester.pumpAndSettle();
    if (then != null) {
      await then();
      await tester.pumpAndSettle();
    }
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final out = File('build/snapshots/$name.png')..createSync(recursive: true);
      out.writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    services.sharing.reset();
    await tester.pumpWidget(const SizedBox()); // tear the screen down before the next one
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
  }

  testWidgets('snapshots', (tester) async {
    addTearDown(tester.view.reset);

    await shot(tester, '1_login', buildServices(auth: FakeAuth()));
    await shot(tester, '2_map_normal', buildSampleServices(staff: false));
    await shot(tester, '3_map_security', buildSampleServices(staff: false),
        then: () async => tester.tap(find.byTooltip('Security mode')));
    await shot(tester, '4_reports', buildSampleServices(staff: false), then: () => tab(tester, 'Reports'));
    await shot(tester, '5_security_student', buildSampleServices(staff: false),
        size: const Size(400, 1500), then: () => tab(tester, 'Security'));
    await shot(tester, '6_security_staff', buildSampleServices(staff: true), then: () => tab(tester, 'Security'));
    await shot(tester, '7_settings', buildSampleServices(staff: false), then: () => tab(tester, 'Settings'));
    await shot(tester, '8_desktop_window', buildSampleServices(staff: false), size: const Size(1100, 700));

    // A glass bottom sheet: tap the Library on the map.
    await shot(tester, '9_map_sheet', buildSampleServices(staff: false),
        then: () async => tester.tapAt(tester.getCenter(find.byKey(const Key('campus-canvas')))));

    // Sharing ON: the draining ring and the rolling countdown (a 30-minute share, 12 minutes in).
    final sharingOn = buildSampleServices(staff: false);
    await sharingOn.sharing.start(
      minutes: 30,
      untilArrive: false,
      mode: ShareMode.demo,
      start: const Place(id: 'library', name: 'Library', kind: 'building', x: 0.5, y: 0.5),
    );
    await shot(tester, '10_sharing_on', sharingOn, size: const Size(400, 1500), then: () => tab(tester, 'Security'));

    // The report form.
    await shot(tester, '11_submit_form', buildSampleServices(staff: false), then: () async {
      await tab(tester, 'Reports');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit a report'));
    });

    // A staff member opening one report.
    await shot(tester, '12_staff_detail', buildSampleServices(staff: true), then: () async {
      await tab(tester, 'Security');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('staff-card-1')));
    });
  });
}
