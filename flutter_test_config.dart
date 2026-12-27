// Runs before every test file (in test/ and tool/). It switches on the phone's
// "Remove animations" setting for the test, so the background motion stands
// still and `pumpAndSettle` can finish. Motion itself is tested on purpose in
// test/glass_test.dart.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
  });
  await testMain();
}
