import 'package:flutter/material.dart';

import '../services/app_services.dart';
import '../widgets/glass/glass.dart';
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
    return GlassScaffold(
      // The tabs scroll under the floating glass bar, so the glass has something to bend.
      extendBody: true,
      // IndexedStack keeps every tab alive so switching tabs does not reload them.
      body: _TabEntrance(
        index: _tab,
        child: IndexedStack(
          index: _tab,
          children: [
            MapScreen(services: widget.services),
            ReportsScreen(services: widget.services),
            SecurityScreen(services: widget.services),
            SettingsScreen(services: widget.services),
          ],
        ),
      ),
      bottomNavigationBar: GlassNavBar(
        selectedIndex: _tab,
        onSelected: (i) => setState(() => _tab = i),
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

/// Each time the tab changes, the new tab fades in and rises a little.
/// (The tabs are never rebuilt or reloaded; only their wrapper moves.)
class _TabEntrance extends StatefulWidget {
  const _TabEntrance({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<_TabEntrance> createState() => _TabEntranceState();
}

class _TabEntranceState extends State<_TabEntrance> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 360), value: 1);
  late final Animation<double> _curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

  @override
  void didUpdateWidget(_TabEntrance old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && motionOn(context)) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.0, end: 1.0).animate(_curve),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(_curve),
        child: widget.child,
      ),
    );
  }
}
