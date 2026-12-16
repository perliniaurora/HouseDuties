import 'package:flutter/material.dart';

import '../constants/design_tokens.dart';

class AppTheme {
  static const Color creamBg = AppColors.creamBg;
  static const Color cardBg = AppColors.cardBg;
  static const Color cardBorder = AppColors.cardBorder;
  static const Color sageAccent = AppColors.sageAccent;
  static const Color sageBanner = AppColors.sageBanner;
  static const Color inkDark = AppColors.inkDark;
  static const Color inkMuted = AppColors.inkMuted;

  static ThemeData get light => ThemeData(
    scaffoldBackgroundColor: creamBg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: sageAccent,
      surface: creamBg,
    ),
    useMaterial3: true,
  );
}
