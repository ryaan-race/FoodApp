import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Leaf green, turmeric and steel: the same look as the website.
abstract final class Brand {
  static const accent = Color(0xFFF7B91C);
  static const onAccent = Color(0xFF1C1503);

  /// The paper slip in the cart, the same in both themes.
  static const paper = Color(0xFFFFFDF4);
  static const onPaper = Color(0xFF16211D);
  static const onPaperMuted = Color(0xFF5B5A4C);

  static const radius = 16.0;
  static const condensed = 'Anek Latin Condensed';
}

const _dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Brand.accent,
  onPrimary: Brand.onAccent,
  primaryContainer: Color(0xFF3A3212),
  onPrimaryContainer: Color(0xFFFFE9A8),
  secondary: Color(0xFF5CC98A),
  onSecondary: Color(0xFF05170E),
  error: Color(0xFFFF8068),
  onError: Color(0xFF2B0700),
  surface: Color(0xFF0D1916),
  onSurface: Color(0xFFF0F5EF),
  onSurfaceVariant: Color(0xFF9BB1A7),
  surfaceContainer: Color(0xFF152621),
  surfaceContainerHigh: Color(0xFF152621),
  surfaceContainerHighest: Color(0xFF1D332C),
  outline: Color(0xFF6F8A7F),
  outlineVariant: Color(0xFF28423A),
);

const _light = ColorScheme(
  brightness: Brightness.light,
  // Turmeric is too pale to read as text on a light page, so ink marks things.
  primary: Color(0xFF13251E),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFFFE9A8),
  onPrimaryContainer: Color(0xFF3D2C00),
  secondary: Color(0xFF0F6F42),
  onSecondary: Color(0xFFFFFFFF),
  error: Color(0xFFB83018),
  onError: Color(0xFFFFFFFF),
  surface: Color(0xFFEAF0ED),
  onSurface: Color(0xFF13251E),
  onSurfaceVariant: Color(0xFF51665C),
  surfaceContainer: Color(0xFFFFFFFF),
  surfaceContainerHigh: Color(0xFFFFFFFF),
  surfaceContainerHighest: Color(0xFFDBE5E0),
  outline: Color(0xFF6F857B),
  outlineVariant: Color(0xFFC9D6CF),
);

ThemeData appTheme(Brightness brightness) {
  final colors = brightness == Brightness.light ? _light : _dark;
  final base = ThemeData(colorScheme: colors, useMaterial3: true, fontFamily: 'Anek Latin');
  final text = base.textTheme.apply(bodyColor: colors.onSurface, displayColor: colors.onSurface);
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(13));
  const buttonText = TextStyle(fontFamily: 'Anek Latin', fontWeight: FontWeight.w700, fontSize: 17);

  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, fontSize: 30, height: 1.1),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, fontSize: 23, height: 1.15),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 18, height: 1.2),
      bodyLarge: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500, letterSpacing: 0),
      bodyMedium: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500, fontSize: 15.5, letterSpacing: 0),
      bodySmall: text.bodySmall?.copyWith(fontWeight: FontWeight.w500, fontSize: 14, letterSpacing: 0),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.accent,
        foregroundColor: Brand.onAccent,
        minimumSize: const Size(64, 52),
        textStyle: buttonText,
        shape: rounded,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.onSurface,
        backgroundColor: colors.surfaceContainerHighest,
        side: BorderSide.none,
        minimumSize: const Size(64, 50),
        textStyle: buttonText,
        shape: rounded,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.radius)),
    ),
    searchBarTheme: SearchBarThemeData(
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(colors.surfaceContainer),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: colors.surfaceContainerHighest,
        foregroundColor: colors.onSurfaceVariant,
        selectedBackgroundColor: colors.surface,
        selectedForegroundColor: colors.onSurface,
        side: BorderSide(color: colors.surfaceContainerHighest, width: 3),
        minimumSize: const Size(64, 50),
        textStyle: buttonText.copyWith(fontSize: 16),
        shape: rounded,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Anek Latin',
          fontSize: 14,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? colors.onSurface : colors.onSurfaceVariant,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) =>
            IconThemeData(color: states.contains(WidgetState.selected) ? colors.primary : colors.onSurfaceVariant),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, fontSize: 22),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainer,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 24),
  );
}

/// Dark until the customer picks light. The choice is kept on the phone.
class ThemeChoice extends Notifier<ThemeMode> {
  static const _key = 'theme';

  @override
  ThemeMode build() {
    SharedPreferences.getInstance().then((prefs) {
      if (ref.mounted && prefs.getString(_key) == 'light') state = ThemeMode.light;
    });
    return ThemeMode.dark;
  }

  Future<void> toggle() async {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await (await SharedPreferences.getInstance()).setString(_key, state.name);
  }
}

final themeProvider = NotifierProvider<ThemeChoice, ThemeMode>(ThemeChoice.new);
