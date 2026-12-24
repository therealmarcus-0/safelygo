import 'package:flutter/material.dart';

import '../data/models.dart';
import '../services/app_services.dart';
import 'auth/legal_screen.dart';

/// Screen 5: who you are, legal pages, and log out.
/// (More settings arrive during polish.)
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<Profile> _profile = widget.services.profiles.loadMine();

  void _retry() => setState(() => _profile = widget.services.profiles.loadMine());

  @override
  Widget build(BuildContext context) {
    final email = widget.services.auth.currentEmail;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FutureBuilder<Profile>(
            future: _profile,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.error_outline),
                    title: const Text('Could not load your profile'),
                    trailing: TextButton(onPressed: _retry, child: const Text('Retry')),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Card(child: ListTile(title: Text('Loading...')));
              }
              final profile = snapshot.data!;
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                  title: Text(profile.fullName.isEmpty ? 'Student' : profile.fullName),
                  subtitle: Text('${email ?? ''}\n${profile.isStaff ? 'Campus safety staff' : 'Student'}'),
                  isThreeLine: true,
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy policy'),
                  onTap: () => LegalScreen.open(context, LegalPage.privacy),
                ),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms'),
                  onTap: () => LegalScreen.open(context, LegalPage.terms),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
            onPressed: () => widget.services.auth.signOut(),
          ),
        ],
      ),
    );
  }
}
