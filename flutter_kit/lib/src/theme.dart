import 'package:flutter/material.dart';

/// Material 3 light & dark themes aligned with Laravel Starter Kits (Flux UI / shadcn zinc palette).
class LaravelTheme {
  LaravelTheme._();

  static const Color _zinc900 = Color(0xFF18181B);
  static const Color _zinc800 = Color(0xFF27272A);
  static const Color _zinc100 = Color(0xFFF4F4F5);
  static const Color _zinc50 = Color(0xFFFAFAFA);
  static const Color _laravelRed = Color(0xFFFF2D20);

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: _zinc900,
      onPrimary: Colors.white,
      secondary: _laravelRed,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: _zinc900,
      outline: Color(0xFFE4E4E7),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: _zinc50,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: _zinc900,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE4E4E7)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFD4D4D8)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFD4D4D8)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: _zinc100,
      onPrimary: _zinc900,
      secondary: _laravelRed,
      onSecondary: Colors.white,
      surface: _zinc900,
      onSurface: _zinc100,
      outline: _zinc800,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF09090B),
      appBarTheme: const AppBarTheme(
        backgroundColor: _zinc900,
        foregroundColor: _zinc100,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: _zinc900,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _zinc800),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _zinc900,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _zinc800),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _zinc800),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  static ThemeMode parseThemeMode(String? appearance) {
    switch (appearance?.toLowerCase()) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
