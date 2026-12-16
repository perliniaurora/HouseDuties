import 'package:flutter/material.dart';

import '../constants/design_tokens.dart';

class AppTheme {
  static ThemeData get light => ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.lightBackground,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          surface: AppColors.lightBackground,
          onSurface: AppColors.lightText,
          outline: AppColors.lightBorder,
        ),
    cardColor: AppColors.lightSurface,
    dividerColor: AppColors.lightBorder,
    useMaterial3: true,
  );

  static ThemeData get dark => ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.darkBackground,
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: AppColors.darkPrimary,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.darkPrimary,
          secondary: AppColors.darkSecondary,
          surface: AppColors.darkBackground,
          onSurface: AppColors.darkText,
          outline: AppColors.darkBorder,
        ),
    cardColor: AppColors.darkSurface,
    dividerColor: AppColors.darkBorder,
    useMaterial3: true,
  );
}
