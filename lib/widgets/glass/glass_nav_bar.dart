import 'package:flutter/material.dart';

import '../../theme.dart';
import 'glass_panel.dart';

/// The bottom navigation: a floating bar of liquid glass. It is still Flutter's
/// normal [NavigationBar] inside (same tabs, same labels), just see-through.
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({super.key, required this.selectedIndex, required this.onSelected, required this.destinations});

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: GlassPanel(
          radius: 30,
          liquid: true,
          blur: 24,
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              elevation: 0,
              height: 66,
              indicatorColor: AppColors.teal.withValues(alpha: 0.28),
              indicatorShape: const StadiumBorder(),
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(
                  fontFamily: 'Roboto',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: states.contains(WidgetState.selected) ? AppColors.teal : const Color(0xCCFFFFFF),
                ),
              ),
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(color: states.contains(WidgetState.selected) ? AppColors.teal : const Color(0xCCFFFFFF)),
              ),
            ),
            child: NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelected,
              destinations: destinations,
            ),
          ),
        ),
      ),
    );
  }
}
