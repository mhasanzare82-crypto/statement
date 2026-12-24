import 'package:material_ui/material_ui.dart';

abstract final class StatementTheme {
  static const background = Color(0xFF0B0F14);
  static const surface = Color(0xFF121922);
  static const panel = Color(0xFF18222D);
  static const positive = Color(0xFF20C997);
  static const negative = Color(0xFFFF5C6C);

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: positive,
      brightness: Brightness.dark,
      surface: surface,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      cardColor: panel,
      dividerColor: const Color(0xFF293541),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: Color(0xFF24483F),
        selectedIconTheme: IconThemeData(color: positive),
        unselectedIconTheme: IconThemeData(color: Color(0xFF91A0AE)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
