import 'package:url_launcher/url_launcher.dart';

/// Opens the phone's dialer with a number typed in (the person still has to
/// press the green call button). Tests pass in a fake instead.
typedef PhoneLauncher = Future<bool> Function(String number);

/// Every number in this app is fake: 555-0100 to 555-0199 (the range reserved
/// for fiction). The database enforces this too; checking again here means a
/// real number could never be put behind a button even if the data were wrong.
bool isFakeNumber(String number) => RegExp(r'^555-01[0-9]{2}$').hasMatch(number);

Future<bool> openDialer(String number) async {
  if (!isFakeNumber(number)) return false;
  try {
    return await launchUrl(Uri(scheme: 'tel', path: number));
  } catch (_) {
    return false;
  }
}
