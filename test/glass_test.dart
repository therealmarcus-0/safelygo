// Tests for the glass kit (lib/widgets/glass/): the pieces every screen is built from.
// The whole test suite runs with the phone's "Remove animations" setting ON (see
// flutter_test_config.dart); tests here that need motion turn it OFF again.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/widgets/glass/glass.dart';
import 'package:safelygo/widgets/glass/glass_shaders.dart';

/// Wraps a widget the way the real app does (clock + material), so glass has what it expects.
Widget host(Widget child) => MaterialApp(
      home: AmbientClock(child: Scaffold(body: Center(child: child))),
    );

/// Turns "Remove animations" on or off for one test.
void setMotion(WidgetTester tester, {required bool on}) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: !on);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  group('RollingNumber', () {
    testWidgets('with motion off it is one plain Text (so it reads normally)', (tester) async {
      await tester.pumpWidget(host(const RollingNumber('12')));
      expect(find.text('12'), findsOneWidget);
    });

    testWidgets('with motion on, only the digit that changed rolls, and it settles on the new value', (tester) async {
      setMotion(tester, on: true);
      final value = ValueNotifier('19');
      addTearDown(value.dispose);
      await tester.pumpWidget(host(ValueListenableBuilder<String>(
        valueListenable: value,
        builder: (_, v, _) => RollingNumber(v),
      )));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);

      value.value = '20';
      await tester.pump(); // the roll starts: old and new digits are both on screen for a moment
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('9'), findsOneWidget); // the old ones digit is still leaving
      expect(find.text('0'), findsOneWidget); // the new one is arriving

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('2'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('9'), findsNothing); // the old digit is gone
      expect(find.text('1'), findsNothing);
    });

    testWidgets('a screen reader hears the whole number, not separate digits', (tester) async {
      setMotion(tester, on: true);
      await tester.pumpWidget(host(const RollingNumber('4:07')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel('4:07'), findsOneWidget);
    });

    testWidgets('the number can get longer (9 -> 10) without breaking', (tester) async {
      setMotion(tester, on: true);
      final value = ValueNotifier('9');
      addTearDown(value.dispose);
      await tester.pumpWidget(host(ValueListenableBuilder<String>(
        valueListenable: value,
        builder: (_, v, _) => RollingNumber(v),
      )));
      value.value = '10';
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
    });
  });

  group('motion', () {
    testWidgets('with motion off nothing loops: the screen settles', (tester) async {
      await tester.pumpWidget(host(const AuroraBackground(child: GlassPanel(child: SizedBox(width: 50, height: 50)))));
      await tester.pumpAndSettle(); // would time out if something were still animating
      expect(AmbientClock.of(tester.element(find.byType(GlassPanel))).value, ambientRestPhase);
    });

    testWidgets('with motion on the shared clock advances', (tester) async {
      setMotion(tester, on: true);
      await tester.pumpWidget(host(const Builder(builder: _clockProbe)));
      final before = _lastClock!.value;
      await tester.pump(const Duration(seconds: 5));
      expect(_lastClock!.value, greaterThan(before));
    });

    testWidgets('turning motion off again stops the clock on its calm frame', (tester) async {
      setMotion(tester, on: true);
      await tester.pumpWidget(host(const Builder(builder: _clockProbe)));
      await tester.pump(const Duration(seconds: 3));
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pumpWidget(host(const Builder(builder: _clockProbe)));
      await tester.pumpAndSettle();
      expect(_lastClock!.value, ambientRestPhase);
    });
  });

  group('GlassPanel', () {
    testWidgets('builds and shows its child (frosted glass)', (tester) async {
      await tester.pumpWidget(host(const GlassPanel(child: Text('hello'))));
      expect(find.text('hello'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the liquid lens falls back to frosted glass where it is not supported', (tester) async {
      // The test engine has no Impeller, so the lens is unavailable here.
      expect(GlassShaders.supported, isFalse);
      await tester.pumpWidget(host(const GlassPanel(liquid: true, radius: 30, child: Text('lens'))));
      await tester.pump();
      expect(find.text('lens'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a button inside glass still gets taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(GlassPanel(child: TextButton(onPressed: () => taps++, child: const Text('go')))));
      await tester.tap(find.text('go'));
      expect(taps, 1);
    });

    testWidgets('FauxGlass (no blur) passes taps to its onTap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(FauxGlass(onTap: () => taps++, child: const Text('card'))));
      await tester.tap(find.text('card'));
      expect(taps, 1);
    });
  });

  group('liquid glass shader', () {
    test('the refraction shader compiles and has the uniforms the engine needs', () async {
      // FragmentProgram.fromAsset throws if the GLSL did not compile when the
      // app's assets were built, so this proves the shader file is valid.
      final program = await ui.FragmentProgram.fromAsset('shaders/liquid_refract.frag');
      final shader = program.fragmentShader();
      addTearDown(shader.dispose);
      // uSize (2 floats, filled in by the engine), uRadius, uBevel: 4 floats in all.
      shader.setFloat(2, 30);
      shader.setFloat(3, 20);
      expect(() => shader.setFloat(4, 1), throwsA(anything)); // there is no fifth float
    });
  });
}

Animation<double>? _lastClock;
Widget _clockProbe(BuildContext context) {
  _lastClock = AmbientClock.of(context);
  return const SizedBox();
}
