// DEV-ONLY PREVIEW: the real SafelyGo screens running on made-up sample data,
// with no Supabase and no internet needed. Nothing is saved anywhere.
//
//   flutter run -d linux -t tool/preview_main.dart
//   flutter run -d linux -t tool/preview_main.dart --dart-define=PREVIEW_STAFF=true
//
// It reuses the fake services from the tests (test/fakes.dart). It is never
// part of the real app: the real app starts from lib/main.dart.
import 'package:flutter/material.dart';
import 'package:safelygo/app.dart';

import 'sample_services.dart';

void main() {
  const staff = bool.fromEnvironment('PREVIEW_STAFF');
  final services = buildSampleServices(staff: staff);

  runApp(
    Directionality(
      textDirection: TextDirection.ltr, // a Banner needs this above it
      child: Banner(
        message: 'PREVIEW',
        location: BannerLocation.topEnd,
        textDirection: TextDirection.ltr,
        child: SafelyGoApp(services: services),
      ),
    ),
  );
}
