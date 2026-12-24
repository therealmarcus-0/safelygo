import 'package:flutter/material.dart';

import '../services/app_services.dart';
import 'map/map_screen.dart';
import 'reports/reports_screen.dart';
import 'security/security_screen.dart';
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
          MapScreen(services: widget.services),
          ReportsScreen(services: widget.services),
          SecurityScreen(services: widget.services),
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
