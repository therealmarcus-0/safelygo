import 'dart:math';

/// Makes a random version-4 UUID (like 3f2b8c1e-....). The app makes the
/// report id itself so the photo can be uploaded to a folder named after it
/// before the report is sent.
String newUuid() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant
  String hex(int from, int to) =>
      bytes.sublist(from, to).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// "just now", "5 min ago", "3 h ago", "2 d ago".
String timeAgo(DateTime then, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(then);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  return '${diff.inDays} d ago';
}

/// "Dec 24, 3:05 PM"
String formatDateTime(DateTime t) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final hour12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final minute = t.minute.toString().padLeft(2, '0');
  final ampm = t.hour < 12 ? 'AM' : 'PM';
  return '${months[t.month - 1]} ${t.day}, $hour12:$minute $ampm';
}

String? validateEmail(String? value) {
  final s = (value ?? '').trim();
  if (s.isEmpty) return 'Enter your email';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'That does not look like an email';
  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.length < 8) return 'Use at least 8 characters';
  return null;
}

String? validateName(String? value) {
  final s = (value ?? '').trim();
  if (s.isEmpty) return 'Enter your name';
  if (s.length > 80) return 'Keep it under 80 characters';
  return null;
}
