import 'package:athaar/core/design_system/athaar_colors.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AthaarTheme {
  static ThemeData get light {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AthaarColors.forest,
          brightness: Brightness.light,
        ).copyWith(
          primary: AthaarColors.forest,
          onPrimary: Colors.white,
          secondary: AthaarColors.mutedGold,
          onSecondary: AthaarColors.lightText,
          tertiary: AthaarColors.sage,
          surface: AthaarColors.lightSurface,
          onSurface: AthaarColors.lightText,
          onSurfaceVariant: AthaarColors.lightTextMuted,
          surfaceContainer: AthaarColors.lightSurfaceAlt,
          outline: const Color(0xFFD7DCCF),
          error: AthaarColors.error,
        );

    return _build(
      colorScheme: scheme,
      scaffoldBackgroundColor: AthaarColors.lightBackground,
      mutedTextColor: AthaarColors.lightTextMuted,
    );
  }

  static ThemeData get dark {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AthaarColors.forest,
          brightness: Brightness.dark,
        ).copyWith(
          primary: const Color(0xFF9BC5A8),
          onPrimary: const Color(0xFF12382B),
          secondary: const Color(0xFFD4B77F),
          onSecondary: AthaarColors.lightText,
          tertiary: const Color(0xFFB7C9AD),
          surface: AthaarColors.darkSurface,
          onSurface: AthaarColors.darkText,
          onSurfaceVariant: AthaarColors.darkTextMuted,
          surfaceContainer: AthaarColors.darkSurfaceAlt,
          outline: const Color(0xFF53675B),
          error: const Color(0xFFFFB4AB),
        );

    return _build(
      colorScheme: scheme,
      scaffoldBackgroundColor: AthaarColors.darkBackground,
      mutedTextColor: AthaarColors.darkTextMuted,
    );
  }

  static ThemeData _build({
    required ColorScheme colorScheme,
    required Color scaffoldBackgroundColor,
    required Color mutedTextColor,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Cairo',
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      dividerColor: colorScheme.outlineVariant,
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackgroundColor,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 21,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          );
        }),
      ),
      textTheme: base.textTheme
          .apply(
            bodyColor: colorScheme.onSurface,
            displayColor: colorScheme.onSurface,
          )
          .copyWith(
            bodySmall: base.textTheme.bodySmall?.copyWith(
              color: mutedTextColor,
            ),
          ),
    );
  }
}
