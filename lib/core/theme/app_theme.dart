import 'package:material_ui/material_ui.dart';

/// Material 3 light/dark themes.
abstract final class AppTheme {
  static const Color _seed = Color(
    0xFFC62828,
  ); // strong red, matches muscle map

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      visualDensity: VisualDensity.standard,
      appBarTheme: const AppBarTheme(centerTitle: false),
    );
  }
}
