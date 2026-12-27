import 'package:flutter/material.dart';
import '../../widgets/glass/glass.dart';

enum LegalPage { privacy, terms }

/// Short privacy policy and terms pages. These are drafts for the contest;
/// polish week (build step 8) is when they get their final wording.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.page});
  final LegalPage page;

  static void open(BuildContext context, LegalPage page) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LegalScreen(page: page)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPrivacy = page == LegalPage.privacy;
    return GlassScaffold(
      appBar: AppBar(title: Text(isPrivacy ? 'Privacy policy' : 'Terms')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            GlassPanel(
              radius: 24,
              padding: const EdgeInsets.all(20),
              child: Text(isPrivacy ? _privacy : _terms),
            ),
          ],
        ),
      ),
    );
  }

  static const _privacy =
      '''SafelyGo is a student project for a fictional school, Scholars University. All people, places and reports in it are made up.

What we store: your name, your email, and the reports you send.

Who sees your reports: other students see only a report's category, building and status. They never see who sent it or what you wrote. Campus safety staff can see everything about a report, including who sent it.

Location sharing: it is off until you turn it on. It lasts only as long as the timer you choose and can be stopped at any time. Only the trusted contacts you picked, who accepted, can see it. SafelyGo does not keep a history of where you were.

Emergency numbers in this app are fake and do not call real services. In a real emergency, use your real local emergency number.''';

  static const _terms = '''By using SafelyGo you agree to:

1. Send only honest reports. False reports are not allowed.
2. Share your location only with people you trust.
3. Not try to read other people's reports or locations.

SafelyGo is a demonstration app. It is not connected to any real emergency service and must not be relied on in a real emergency.''';
}
