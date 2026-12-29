import 'package:flutter/material.dart';

import '../constants/design_tokens.dart';

class AppTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final background = dark
        ? AppColors.darkBackground
        : AppColors.lightBackground;
    final surface = dark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = dark ? AppColors.darkBorder : AppColors.lightBorder;
    final text = dark ? AppColors.darkText : AppColors.lightText;
    final muted = dark ? AppColors.darkMuted : AppColors.lightMuted;
    final primary = dark ? AppColors.darkPrimary : AppColors.primary;
    final onPrimary = dark ? AppColors.darkOnPrimary : AppColors.onPrimary;
    final secondary = dark ? AppColors.darkSecondary : AppColors.secondary;
    final onSecondary = dark
        ? AppColors.darkOnSecondary
        : AppColors.onSecondary;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary: onPrimary,
          primaryContainer: dark
              ? AppColors.darkPrimaryContainer
              : AppColors.primaryContainer,
          onPrimaryContainer: primary,
          secondary: secondary,
          onSecondary: onSecondary,
          secondaryContainer: dark
              ? AppColors.darkSecondaryContainer
              : AppColors.secondaryContainer,
          onSecondaryContainer: dark
              ? AppColors.darkOnSecondaryContainer
              : AppColors.onSecondaryContainer,
          tertiary: secondary,
          onTertiary: onSecondary,
          tertiaryContainer: dark
              ? AppColors.darkSecondaryContainer
              : AppColors.secondaryContainer,
          onTertiaryContainer: dark
              ? AppColors.darkOnSecondaryContainer
              : AppColors.onSecondaryContainer,
          error: dark ? AppColors.darkError : AppColors.error,
          onError: dark ? const Color(0xFF491818) : Colors.white,
          errorContainer: dark
              ? const Color(0xFF4A2525)
              : const Color(0xFFFCE9E9),
          onErrorContainer: dark
              ? AppColors.darkError
              : const Color(0xFF8E2D2D),
          surface: background,
          onSurface: text,
          onSurfaceVariant: muted,
          surfaceDim: dark ? background : const Color(0xFFF0EFEC),
          surfaceBright: dark ? const Color(0xFF383838) : background,
          surfaceContainerLowest: background,
          surfaceContainerLow: dark ? const Color(0xFF1E1E1E) : surface,
          surfaceContainer: surface,
          surfaceContainerHigh: dark
              ? const Color(0xFF2C2C2C)
              : const Color(0xFFF5F4F1),
          surfaceContainerHighest: dark
              ? const Color(0xFF303030)
              : const Color(0xFFECEDE9),
          outline: dark ? AppColors.darkOutline : AppColors.lightOutline,
          outlineVariant: border,
          inverseSurface: dark ? AppColors.lightSurface : AppColors.darkSurface,
          onInverseSurface: dark ? AppColors.lightText : AppColors.darkText,
          inversePrimary: dark ? AppColors.primary : AppColors.darkPrimary,
          surfaceTint: Colors.transparent,
        );

    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      colorScheme: scheme,
      cardColor: surface,
      dividerColor: border,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w400,
          color: text,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: BorderSide(color: scheme.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: primary),
      ),
    );
  }
}
