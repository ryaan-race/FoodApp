import 'package:material_ui/material_ui.dart';

const _brand = Color(0xFFA83A14);

ThemeData appTheme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(
    seedColor: _brand,
    brightness: brightness,
    primary: brightness == Brightness.light ? _brand : null,
  );
  return ThemeData(
    colorScheme: colors,
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(64, 52))),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}
