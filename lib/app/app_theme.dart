import 'package:flutter/material.dart';

class AppTheme {
  static const Color creamBg = Color(0xFFF6F1E8);
  static const Color cardBg = Color(0xFFFAF7F2);
  static const Color cardBorder = Color(0xFFE5DFD5);
  static const Color sageAccent = Color(0xFF75947D);
  static const Color sageBanner = Color(0xFF8CA692);
  static const Color inkDark = Color(0xFF1A1A1A);
  static const Color inkMuted = Color(0xFF5A5650);

  static ThemeData get light => ThemeData(
    scaffoldBackgroundColor: creamBg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: sageAccent,
      surface: creamBg,
    ),
    useMaterial3: true,
  );
}
