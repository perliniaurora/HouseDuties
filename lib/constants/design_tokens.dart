import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Light theme: white background, almost-white cards, warm neutral accents.
  static const Color lightBackground = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFFAF9F7);
  static const Color lightBorder = Color(0xFFE4E2DE);
  static const Color lightText = Color(0xFF242824);
  static const Color lightMuted = Color(0xFF626962);
  static const Color lightOutline = Color(0xFF858982);

  static const Color primary = Color(0xFF39796A);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFFDEEBE5);
  static const Color secondary = Color(0xFFDF9250);
  static const Color onSecondary = Color(0xFF332014);
  static const Color secondaryContainer = Color(0xFFF7EFE5);
  static const Color onSecondaryContainer = Color(0xFF925323);
  static const Color success = primary;
  static const Color successContainer = Color(0xFFE5EFE8);
  static const Color warning = Color(0xFFA65F2B);
  static const Color error = Color(0xFFB53F3F);
  static const Color weatherCool = Color(0xFF687C91);

  // Dark theme: neutral charcoal surfaces, lighter accents for contrast.
  static const Color darkBackground = Color(0xFF141414);
  static const Color darkSurface = Color(0xFF242424);
  static const Color darkBorder = Color(0xFF3B3B3B);
  static const Color darkText = Color(0xFFF3F3F3);
  static const Color darkMuted = Color(0xFFB8B8B8);
  static const Color darkOutline = Color(0xFF8C8C8C);

  static const Color darkPrimary = Color(0xFF92C8B7);
  static const Color darkOnPrimary = Color(0xFF17392E);
  static const Color darkPrimaryContainer = Color(0xFF30473F);
  static const Color darkSecondary = Color(0xFFEEB07D);
  static const Color darkOnSecondary = Color(0xFF332014);
  static const Color darkSecondaryContainer = Color(0xFF3B3028);
  static const Color darkOnSecondaryContainer = darkSecondary;
  static const Color darkSuccess = darkPrimary;
  static const Color darkSuccessContainer = Color(0xFF293C34);
  static const Color darkWarning = darkSecondary;
  static const Color darkError = Color(0xFFF2A5A5);
  static const Color darkWeatherCool = Color(0xFFA4B8CB);

  // The hero banner intentionally keeps its deeper brand colour in both modes.
  static const Color bannerBackground = primary;
  static const Color bannerText = Color(0xFFFFFFFF);
  static const Color bannerMuted = Color(0xFFE5F4EE);
  static const Color bannerAction = secondary;
  static const Color bannerOnAction = onSecondary;

  static Color successFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkSuccess : success;

  static Color successContainerFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkSuccessContainer : successContainer;

  // Use this stronger foreground rather than the lighter orange on white.
  static Color warningFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkWarning : warning;

  static Color weatherCoolFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkWeatherCool : weatherCool;
}
