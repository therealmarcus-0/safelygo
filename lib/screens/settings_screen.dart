import 'package:flutter/material.dart';

import '../data/models.dart';
import '../services/app_services.dart';
import 'auth/legal_screen.dart';
import '../widgets/glass/glass.dart';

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

  void _retry() => setState(() {
      _profile = widget.services.profiles.loadMine();
    });

  Future<void> _logOut() async {
    final sharing = widget.services.sharing;
    // Stop sharing FIRST: once signed out, the app can no longer ask the
    // server to delete the share.
    await sharing.stop();
    if (sharing.isSharing) {
      // The server could not be reached, so contacts may still see you.
      if (!mounted) return;
      final goAnyway = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Could not stop sharing'),
          content: const Text(
            'Your location may still be visible to your trusted contacts until the timer ends. '
            'Check your connection and try again, or log out anyway.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay logged in')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Log out anyway')),
          ],
        ),
      );
      if (goAnyway != true) return;
      sharing.reset();
    }
    await widget.services.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.services.auth.currentEmail;
    return Scaffold(
      backgroundColor: Colors.transparent, // the aurora backdrop shows through
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + MediaQuery.paddingOf(context).bottom),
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
              return GlassCard(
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
          GlassCard(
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
            onPressed: _logOut,
          ),
        ],
      ),
    );
  }
}
