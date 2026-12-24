import 'package:flutter/material.dart';

import '../services/app_services.dart';
import 'reports/reports_screen.dart';
import 'settings_screen.dart';

/// The signed-in app: four tabs along the bottom (PLAN.md screens 2 to 5).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.services});
  final AppServices services;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack keeps every tab alive so switching tabs does not reload them.
      body: IndexedStack(
        index: _tab,
        children: [
          const _ComingSoon(
            icon: Icons.map_outlined,
            title: 'Map',
            note: 'The campus map arrives in build step 4.',
          ),
          ReportsScreen(services: widget.services),
          const _ComingSoon(
            icon: Icons.shield_outlined,
            title: 'Security',
            note: 'Emergency contacts, trusted contacts and location sharing arrive in build steps 5 and 6.',
          ),
          SettingsScreen(services: widget.services),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Map'),
          NavigationDestination(icon: Icon(Icons.list_alt_outlined), selectedIcon: Icon(Icons.list_alt), label: 'Reports'),
          NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: 'Security'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

/// A stand-in for screens that are built in later steps.
class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.icon, required this.title, required this.note});
  final IconData icon;
  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text(note, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
