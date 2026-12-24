import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config.dart';
import 'services/app_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Refuse to start if the Supabase settings are missing or unsafe
  // (for example a secret key). The message never includes the key itself.
  final problem = AppConfig.check(AppConfig.supabaseUrl, AppConfig.supabaseKey);
  if (problem != null) {
    runApp(ConfigProblemApp(problem: problem));
    return;
  }

  await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseKey);
  runApp(SafelyGoApp(services: AppServices.real(Supabase.instance.client)));
}
