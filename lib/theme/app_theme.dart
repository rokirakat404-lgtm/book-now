import 'package:flutter/material.dart';

/// Supported reading appearance modes.
enum ReaderSurfaceMode { light, sepia, dark }

/// Preset highlight colors designed for high readability on light, sepia, and dark paper.
class HighlightPalette {
  static const int yellow = 0xFFFFE066;
  static const int green = 0xFF8CE99A;
  static const int blue = 0xFF74C0FC;
  static const int pink = 0xFFFAA2C1;
  static const int orange = 0xFFFFC078;
  static const int purple = 0xFFD0BFFF;

  static const List<int> all = [
    yellow,
    green,
    blue,
    pink,
    orange,
    purple,
  ];

  static String labelFor(int colorValue) {
    switch (colorValue) {
      case yellow:
        return 'أصفر';
      case green:
        return 'أخضر';
      case blue:
        return 'أزرق';
      case pink:
        return 'وردي';
      case orange:
        return 'برتقالي';
      case purple:
        return 'بنفسجي';
      default:
        return 'مخصص';
    }
  }
}

/// Preset pen ink colors for freehand annotations.
class InkPalette {
  static const int charcoal = 0xFF1F2937;
  static const int crimson = 0xFFC92A2A;
  static const int royalBlue = 0xFF1C7ED6;
  static const int forest = 0xFF2B8A3E;
  static const int amber = 0xFFD9480F;
  static const int white = 0xFFF8F9FA;

  static const List<int> all = [
    charcoal,
    crimson,
    royalBlue,
    forest,
    amber,
    white,
  ];
}

/// Warm editorial theme inspired by physical books and fountain-pen notebooks.
class AppTheme {
  static const Color primaryLight = Color(0xFF1F4E46); // Deep forest teal
  static const Color accentWarm = Color(0xFFC27A3E); // Warm terracotta/gold
  static const Color paperBackground = Color(0xFFF7F4EE);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color inkDark = Color(0xFF1E1D1B);
  static const Color inkMuted = Color(0xFF6B655D);

  static const Color sepiaBackground = Color(0xFFF2E6CE);
  static const Color darkBackground = Color(0xFF161614);
  static const Color darkCard = Color(0xFF22211E);

  static ThemeData lightTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: primaryLight,
      primary: primaryLight,
      secondary: accentWarm,
      surface: cardLight,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: paperBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: paperBackground,
        foregroundColor: inkDark,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: inkDark,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE7E1D6)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE0D9CC)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE0D9CC)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryLight, width: 1.6),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryLight,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static ThemeData darkTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF5FA899),
      primary: const Color(0xFF6BB5A5),
      secondary: const Color(0xFFD99559),
      surface: darkCard,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: darkBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBackground,
        foregroundColor: Color(0xFFF3EFE8),
        elevation: 0,
        scrolledUnderElevation: 0.5,
        titleTextStyle: TextStyle(
          color: Color(0xFFF3EFE8),
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF33312C)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF3D3A34)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF3D3A34)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF6BB5A5), width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  /// Background canvas behind PDF pages for the chosen surface mode.
  static Color readerBackdrop(ReaderSurfaceMode mode) {
    switch (mode) {
      case ReaderSurfaceMode.light:
        return const Color(0xFFE7E2D9);
      case ReaderSurfaceMode.sepia:
        return const Color(0xFFDCCBB0);
      case ReaderSurfaceMode.dark:
        return const Color(0xFF0E0E0D);
    }
  }

  /// Color filter applied strictly to rendered PDF page bitmaps (leaving overlays untouched).
  static ColorFilter? pageColorFilter(ReaderSurfaceMode mode) {
    switch (mode) {
      case ReaderSurfaceMode.light:
        return null;
      case ReaderSurfaceMode.sepia:
        return const ColorFilter.matrix(<double>[
          0.95, 0.04, 0.00, 0, 12,
          0.03, 0.89, 0.02, 0, 4,
          0.00, 0.06, 0.72, 0, -4,
          0, 0, 0, 1, 0,
        ]);
      case ReaderSurfaceMode.dark:
        return const ColorFilter.matrix(<double>[
          -0.88, 0, 0, 0, 232,
          0, -0.88, 0, 0, 228,
          0, 0, -0.88, 0, 220,
          0, 0, 0, 1, 0,
        ]);
    }
  }

  static String surfaceLabel(ReaderSurfaceMode mode) {
    switch (mode) {
      case ReaderSurfaceMode.light:
        return 'نهاري';
      case ReaderSurfaceMode.sepia:
        return 'ورقي دافئ';
      case ReaderSurfaceMode.dark:
        return 'ليلي';
    }
  }
}
