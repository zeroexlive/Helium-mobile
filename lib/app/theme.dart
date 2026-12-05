import 'package:flutter/material.dart';

/// Soft-green Material 3 design tokens from the Helium Android kit
/// (assets/tokens.json): primary #0B7A3E, mint #E3F2E7, background
/// #F3F6F5, text #18332A, muted #536E60; dark #15231D / #23362B.
/// Vazirmatn everywhere; caption 12, body/button 14, section 18,
/// page title 24, key amounts 28.
abstract final class HeliumColors {
  static const primary = Color(0xFF0B7A3E);
  static const mint = Color(0xFFE3F2E7);
  static const background = Color(0xFFF3F6F5);
  static const surface = Color(0xFFFFFFFF);
  static const text = Color(0xFF18332A);
  static const muted = Color(0xFF536E60);
  static const danger = Color(0xFFB74242);
  static const warning = Color(0xFF9A681E);
  static const darkBackground = Color(0xFF15231D);
  static const darkSurface = Color(0xFF23362B);
}

const accentChoices = <Color>[
  HeliumColors.primary,
  Color(0xFF087F70),
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFFB45309),
];

ThemeData heliumTheme({required bool dark, required Color accent}) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: accent,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: accent,
        surface: dark ? HeliumColors.darkSurface : HeliumColors.surface,
        onSurface: dark ? const Color(0xFFE7F0EA) : HeliumColors.text,
        error: HeliumColors.danger,
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Vazirmatn',
    scaffoldBackgroundColor: dark
        ? HeliumColors.darkBackground
        : HeliumColors.background,
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineSmall: const TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        fontFamily: 'Vazirmatn',
      ),
      titleLarge: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        fontFamily: 'Vazirmatn',
      ),
      titleMedium: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        fontFamily: 'Vazirmatn',
      ),
      bodyMedium: const TextStyle(fontSize: 14, fontFamily: 'Vazirmatn'),
      bodySmall: const TextStyle(fontSize: 12, fontFamily: 'Vazirmatn'),
      labelLarge: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        fontFamily: 'Vazirmatn',
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: dark
          ? HeliumColors.darkBackground
          : HeliumColors.background,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        fontFamily: 'Vazirmatn',
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: dark ? const Color(0xFF33473C) : const Color(0xFFDCE7E0),
        ),
      ),
      margin: const EdgeInsets.only(bottom: 12),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: dark ? const Color(0xFF33473C) : const Color(0xFFD5E2DA),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: dark ? const Color(0xFF33473C) : const Color(0xFFD5E2DA),
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          fontFamily: 'Vazirmatn',
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: HeliumColors.mint,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          fontFamily: 'Vazirmatn',
        ),
      ),
    ),
    listTileTheme: const ListTileThemeData(minTileHeight: 56),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
