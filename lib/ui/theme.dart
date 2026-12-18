import 'package:material_ui/material_ui.dart';

/// Farben im verspielten, kräftigen Lern-App-Stil.
class AppColors {
  static const green = Color(0xFF58CC02);
  static const greenDark = Color(0xFF46A302);
  static const blue = Color(0xFF1CB0F6);
  static const blueDark = Color(0xFF1899D6);
  static const orange = Color(0xFFFF9600);
  static const orangeDark = Color(0xFFE08600);
  static const red = Color(0xFFFF4B4B);
  static const redDark = Color(0xFFEA2B2B);
  static const purple = Color(0xFFCE82FF);
  static const purpleDark = Color(0xFFA568CC);
  static const gold = Color(0xFFFFC800);
  static const ice = Color(0xFF84D8FF);
  static const grey = Color(0xFFE5E5E5);
  static const greyDark = Color(0xFFAFAFAF);
  static const text = Color(0xFF3C3C3C);
  static const textLight = Color(0xFF777777);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.green,
    primary: AppColors.green,
    secondary: AppColors.blue,
    surface: Colors.white,
  );
  const heavy = FontWeight.w800;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.white,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(fontWeight: heavy, color: AppColors.text),
      headlineMedium: TextStyle(fontWeight: heavy, color: AppColors.text),
      headlineSmall: TextStyle(fontWeight: heavy, color: AppColors.text),
      titleLarge: TextStyle(fontWeight: heavy, color: AppColors.text),
      titleMedium: TextStyle(fontWeight: FontWeight.w700, color: AppColors.text),
      bodyLarge: TextStyle(color: AppColors.text),
      bodyMedium: TextStyle(color: AppColors.text),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontWeight: heavy,
        fontSize: 20,
        color: AppColors.text,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.green.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF7F7F7),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.grey, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.grey, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.blue, width: 2),
      ),
    ),
  );
}
