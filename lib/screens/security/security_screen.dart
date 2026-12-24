import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../services/app_services.dart';
import 'emergency_directory.dart';
import 'sharing_card.dart';
import 'trusted_contacts_card.dart';

/// Screen 4. It changes depending on who is logged in:
///  students: call buttons, emergency directory, (later) trusted contacts and
///            location sharing
///  staff:    the report board with full details (admin panel, build step 7)
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  late Future<Profile> _profile = widget.services.profiles.loadMine();

  void _retry() => setState(() {
      _profile = widget.services.profiles.loadMine();
    });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Security')),
      body: FutureBuilder<Profile>(
        future: _profile,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Could not load your account.'),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
                  onPressed: _retry,
                  child: const Text('Try again'),
                ),
              ]),
            );
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          if (snapshot.data!.isStaff) {
            // Built in step 7 (admin panel).
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('Staff report board arrives in build step 7.', textAlign: TextAlign.center),
              ),
            );
          }
          return _StudentSecurity(services: widget.services);
        },
      ),
    );
  }
}

class _StudentSecurity extends StatefulWidget {
  const _StudentSecurity({required this.services});
  final AppServices services;

  @override
  State<_StudentSecurity> createState() => _StudentSecurityState();
}

class _StudentSecurityState extends State<_StudentSecurity> {
  // Pulling down on the screen bumps this and the cards reload.
  final _refresh = ValueNotifier<int>(0);

  @override
  void dispose() {
    _refresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => _refresh.value++,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          EmergencyDirectory(services: widget.services),
          const SizedBox(height: 16),
          SharingCard(services: widget.services, refresh: _refresh),
          const SizedBox(height: 16),
          TrustedContactsCard(services: widget.services, refresh: _refresh),
        ],
      ),
    );
  }
}
