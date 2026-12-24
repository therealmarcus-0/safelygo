import 'dart:convert';

// Reads the Supabase address and PUBLISHABLE key that the app was started with.
//
// Run the app with:  flutter run --dart-define-from-file=.env
// where .env (never committed) contains two lines:
//   SUPABASE_URL=https://<your-project>.supabase.co
//   SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
//
// The app must NEVER contain a secret or service_role key: anyone can pull
// text out of an installed app. check() below refuses to start if it sees one.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Returns null when the settings are fine, otherwise a plain-English
  /// problem to show on screen. It never repeats the key itself.
  static String? check(String url, String key) {
    if (url.isEmpty || key.isEmpty) {
      return 'Supabase is not set up yet.\n\n'
          'Start the app with:\n'
          'flutter run --dart-define-from-file=.env\n\n'
          'and put SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in .env.';
    }
    final urlOk = RegExp(r'^https://[a-z0-9-]+\.supabase\.co/?$').hasMatch(url);
    if (!urlOk) {
      return 'SUPABASE_URL should look like https://<project>.supabase.co '
          '(Project Settings > API), not a dashboard page address.';
    }
    if (_looksLikeSecretKey(key)) {
      return 'The key in SUPABASE_PUBLISHABLE_KEY is a SECRET key. '
          'Secret keys must never be inside the app. '
          'Use the publishable key instead (Project Settings > API Keys).';
    }
    return null;
  }

  static bool _looksLikeSecretKey(String key) {
    if (key.startsWith('sb_secret_')) return true;
    // Older projects use JWT keys. Their middle part says which role they are.
    final parts = key.split('.');
    if (parts.length == 3) {
      try {
        // base64Url.normalize adds the missing "=" padding for us.
        final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
        return payload.contains('"service_role"');
      } catch (_) {
        return false;
      }
    }
    return false;
  }
}
