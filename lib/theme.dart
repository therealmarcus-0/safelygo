import 'package:flutter/material.dart';

import 'data/models.dart';

/// The "Night Watch" colors from PLAN.md.
class AppColors {
  static const navy = Color(0xFF0F1B2D); // background
  static const card = Color(0xFF182740); // slightly lighter than the background
  static const teal = Color(0xFF14B8A6); // buttons and highlights
  static const amber = Color(0xFFF59E0B); // secondary highlights

  // Report status colors stay fixed so they are easy to read.
  static const statusNew = Color(0xFFEF4444); // red
  static const statusInProgress = Color(0xFFF59E0B); // amber
  static const statusResolved = Color(0xFF22C55E); // green

  static Color forStatus(ReportStatus status) => switch (status) {
        ReportStatus.newReport => statusNew,
        ReportStatus.inProgress => statusInProgress,
        ReportStatus.resolved => statusResolved,
      };
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.teal,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.teal,
    onPrimary: const Color(0xFF04201C),
    secondary: AppColors.amber,
    surface: AppColors.navy,
    surfaceContainerHighest: AppColors.card,
    error: const Color(0xFFFF6B6B),
  );

  const hairline = Color(0x1FFFFFFF); // thin light outline instead of heavy shadows

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.navy,
    fontFamily: 'Roboto',
    textTheme: ThemeData(brightness: Brightness.dark).textTheme.copyWith(
          titleLarge: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          titleSmall: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          bodyMedium: const TextStyle(fontSize: 14, height: 1.35),
        ),
    // Screens sit on the aurora backdrop (see widgets/glass), so bars and cards
    // are see-through "glass" instead of solid navy.
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
    }),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Roboto', fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: const Color(0xB8182B48), // translucent, so the backdrop glows through
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: hairline),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      titleTextStyle: TextStyle(fontFamily: 'Roboto', fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
      subtitleTextStyle: TextStyle(fontFamily: 'Roboto', fontSize: 13, height: 1.35, color: Color(0xB3FFFFFF)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.teal.withValues(alpha: 0.22),
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontFamily: 'Roboto', fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.teal,
      foregroundColor: const Color(0xFF04201C),
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      extendedTextStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w700, fontSize: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0x8C1F3150),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: hairline)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.teal, width: 1.6)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0x8C1F3150),
      selectedColor: AppColors.teal.withValues(alpha: 0.28),
      side: const BorderSide(color: hairline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w700, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600, fontSize: 15),
        side: const BorderSide(color: Color(0x40FFFFFF)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}
