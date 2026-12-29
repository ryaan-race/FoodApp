import 'package:material_ui/material_ui.dart';

/// Swiggy-inspired brand tokens, used by the custom widgets that the
/// Material [ColorScheme] does not cover (hero gradient, veg marks, pills).
abstract final class Brand {
  static const orange = Color(0xFFFF5200);
  static const orangeDark = Color(0xFFE04700);
  static const orangeSoft = Color(0xFFFFF1EA);
  static const green = Color(0xFF1BA672);
  static const greenDark = Color(0xFF13855B);
  static const greenSoft = Color(0xFFEAF8F1);
  static const amber = Color(0xFFFFB300);
  static const veg = Color(0xFF1BA672);
  static const nonVeg = Color(0xFFC0392B);

  /// The warm gradient behind the kitchen name on the home hero.
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF7A3D), Brand.orange, Brand.orangeDark],
  );

  static const radius = 16.0;
}

ThemeData appTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  var colors = ColorScheme.fromSeed(seedColor: Brand.orange, brightness: brightness);
  colors = colors.copyWith(
    primary: light ? Brand.orange : const Color(0xFFFFB59A),
    onPrimary: light ? Colors.white : const Color(0xFF5A1A00),
    primaryContainer: light ? Brand.orangeSoft : const Color(0xFF7A2E10),
    onPrimaryContainer: light ? Brand.orangeDark : const Color(0xFFFFE3D6),
    secondary: light ? Brand.green : const Color(0xFF7FD9B4),
    onSecondary: light ? Colors.white : const Color(0xFF003824),
    secondaryContainer: light ? Brand.greenSoft : const Color(0xFF0F5E42),
    onSecondaryContainer: light ? Brand.greenDark : const Color(0xFFCDEFDF),
  );

  final base = ThemeData(colorScheme: colors, useMaterial3: true);
  final text = base.textTheme;

  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.2),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Brand.greenDark,
        side: const BorderSide(color: Color(0xFFD6E9DF)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Brand.radius),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      side: BorderSide(color: colors.outlineVariant),
    ),
    searchBarTheme: SearchBarThemeData(
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(colors.surfaceContainerHighest.withValues(alpha: light ? 0.5 : 1)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      indicatorColor: Brand.orangeSoft,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: states.contains(WidgetState.selected) ? Brand.orange : colors.onSurfaceVariant,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) =>
            IconThemeData(color: states.contains(WidgetState.selected) ? Brand.orange : colors.onSurfaceVariant),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: colors.onSurface),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 24),
  );
}
