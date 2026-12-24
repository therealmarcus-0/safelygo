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

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.navy,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: const CardThemeData(
      color: AppColors.card,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
