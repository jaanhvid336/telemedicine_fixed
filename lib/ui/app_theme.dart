import 'package:flutter/material.dart';

abstract final class CareColors {
  static const navy = Color(0xFF142E4A);
  static const teal = Color(0xFF006D68);
  static const mint = Color(0xFFD9F3EC);
  static const canvas = Color(0xFFFAF9F5);
  static const ink = Color(0xFF182F43);
  static const slate = Color(0xFF4E6171);
  static const rule = Color(0xFFDDE4E4);
  static const danger = Color(0xFFA02A33);
}

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: CareColors.navy).copyWith(
    primary: CareColors.navy,
    onPrimary: Colors.white,
    secondary: CareColors.teal,
    onSecondary: Colors.white,
    secondaryContainer: CareColors.mint,
    onSecondaryContainer: CareColors.teal,
    surface: Colors.white,
    onSurface: CareColors.ink,
    onSurfaceVariant: CareColors.slate,
    outlineVariant: CareColors.rule,
    error: CareColors.danger,
  );
  final typography = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
  ).textTheme.apply(bodyColor: CareColors.ink, displayColor: CareColors.navy);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: Color(0xFF85959B)),
  );
  const buttonSize = Size(64, 48);
  const padding = EdgeInsets.symmetric(horizontal: 18, vertical: 12);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: CareColors.canvas,
    textTheme: typography.copyWith(
      headlineSmall: typography.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      titleLarge: typography.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: typography.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      labelLarge: typography.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: CareColors.navy,
      foregroundColor: Colors.white,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: CareColors.rule),
      ),
    ),
    dividerTheme: const DividerThemeData(color: CareColors.rule, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      prefixIconColor: CareColors.teal,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: CareColors.teal, width: 2),
      ),
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: shape,
        padding: padding,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: buttonSize,
        shape: shape,
        padding: padding,
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: shape,
        padding: padding,
        foregroundColor: CareColors.teal,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: buttonSize,
        shape: shape,
        foregroundColor: CareColors.teal,
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      elevation: 0,
      backgroundColor: Colors.white,
      indicatorColor: CareColors.mint,
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: Colors.white,
      indicatorColor: CareColors.mint,
      selectedIconTheme: IconThemeData(color: CareColors.teal),
      selectedLabelTextStyle: TextStyle(
        color: CareColors.teal,
        fontWeight: FontWeight.w700,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: CareColors.navy,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
  );
}
