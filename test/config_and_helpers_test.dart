import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/config.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/helpers.dart';

String fakeJwt(String role) {
  String part(Map<String, Object> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'role': role})}.signature';
}

void main() {
  group('AppConfig.check (never let a secret key into the app)', () {
    const goodUrl = 'https://abcdefghijklmnopqrst.supabase.co';

    test('accepts a publishable key', () {
      expect(AppConfig.check(goodUrl, 'sb_publishable_abc123'), isNull);
    });
    test('accepts an old-style anon JWT key', () {
      expect(AppConfig.check(goodUrl, fakeJwt('anon')), isNull);
    });
    test('refuses an sb_secret_ key', () {
      expect(AppConfig.check(goodUrl, 'sb_secret_abc123'), contains('SECRET'));
    });
    test('refuses an old-style service_role JWT key', () {
      expect(AppConfig.check(goodUrl, fakeJwt('service_role')), contains('SECRET'));
    });
    test('the message never repeats the key', () {
      final msg = AppConfig.check(goodUrl, 'sb_secret_SUPERPRIVATE')!;
      expect(msg, isNot(contains('SUPERPRIVATE')));
    });
    test('refuses missing settings', () {
      expect(AppConfig.check('', ''), contains('not set up'));
      expect(AppConfig.check(goodUrl, ''), contains('not set up'));
    });
    test('refuses a dashboard page address instead of the API address', () {
      expect(
        AppConfig.check('https://supabase.com/dashboard/project/abc/settings/api-keys', 'sb_publishable_x'),
        contains('SUPABASE_URL'),
      );
    });
  });

  group('helpers', () {
    test('newUuid makes valid, different v4 ids', () {
      final a = newUuid();
      final b = newUuid();
      final v4 = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
      expect(a, matches(v4));
      expect(b, matches(v4));
      expect(a, isNot(b));
    });

    test('timeAgo', () {
      final now = DateTime(2026, 12, 24, 12);
      expect(timeAgo(now, now: now), 'just now');
      expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now), '5 min ago');
      expect(timeAgo(now.subtract(const Duration(hours: 3)), now: now), '3 h ago');
      expect(timeAgo(now.subtract(const Duration(days: 2)), now: now), '2 d ago');
    });

    test('formatDateTime handles midnight and noon', () {
      expect(formatDateTime(DateTime(2026, 12, 24, 0, 5)), 'Dec 24, 12:05 AM');
      expect(formatDateTime(DateTime(2026, 12, 24, 12, 0)), 'Dec 24, 12:00 PM');
      expect(formatDateTime(DateTime(2026, 1, 3, 15, 45)), 'Jan 3, 3:45 PM');
    });

    test('validators', () {
      expect(validateEmail(''), isNotNull);
      expect(validateEmail('nope'), isNotNull);
      expect(validateEmail(' a@b.co '), isNull);
      expect(validatePassword('short'), isNotNull);
      expect(validatePassword('longenough'), isNull);
      expect(validateName('  '), isNotNull);
      expect(validateName('Alice'), isNull);
    });
  });

  group('models', () {
    test('Report.fromMap reads the database row', () {
      final r = Report.fromMap({
        'id': 'r1',
        'category': 'fire_smoke',
        'place_id': 'dorms',
        'status': 'in_progress',
        'created_at': '2026-12-24T15:00:00+00:00',
      });
      expect(r.category, ReportCategory.fireSmoke);
      expect(r.status, ReportStatus.inProgress);
      expect(r.placeId, 'dorms');
    });

    test('every category and status round-trips through its database value', () {
      for (final c in ReportCategory.values) {
        expect(ReportCategory.fromDb(c.dbValue), c);
      }
      for (final s in ReportStatus.values) {
        expect(ReportStatus.fromDb(s.dbValue), s);
      }
      expect(ReportCategory.values.length, 8);
    });
  });
}
