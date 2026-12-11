import 'package:flutter/material.dart';

/// Soft-green Material 3 design tokens from the Helium Android kit
/// (assets/tokens.json, Finance v3): primary #087A43, mint #E6F5EB, background
/// #FFFFFF, text #152820, muted #63756A; dark #14211B / #1F3026.
/// Vazirmatn everywhere; caption 12, body/button 14, section 18,
/// page title 24, key amounts 28.
abstract final class HeliumColors {
  static const primary = Color(0xFF087A43);
  static const mint = Color(0xFFE6F5EB);
  static const background = Color(0xFFFFFFFF);
  static const surface = Color(0xFFFFFFFF);
  static const text = Color(0xFF152820);
  static const muted = Color(0xFF63756A);
  static const danger = Color(0xFFB74242);
  static const warning = Color(0xFF9A681E);
  static const darkBackground = Color(0xFF14211B);
  static const darkSurface = Color(0xFF1F3026);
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
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        fontFamily: 'Vazirmatn',
        color: dark ? const Color(0xFFE8F2EB) : const Color(0xFF064E3B),
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(23),
        side: BorderSide(
          color: dark ? const Color(0xFF35483A) : const Color(0xFFE6EBE7),
        ),
      ),
      margin: const EdgeInsets.only(bottom: 12),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF293D30) : const Color(0xFFF8FAF8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: dark ? const Color(0xFF3C5544) : const Color(0xFFDFE6E0),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: dark ? const Color(0xFF3C5544) : const Color(0xFFDFE6E0),
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          fontFamily: 'Vazirmatn',
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF1F3026) : Colors.white,
      indicatorColor: const Color(0xFFDDF5B5),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    ),
  );
}
