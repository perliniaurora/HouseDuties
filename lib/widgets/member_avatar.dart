import 'package:flutter/material.dart';

import '../constants/design_tokens.dart';
import '../models/avatar_choice.dart';

class MemberAvatar extends StatelessWidget {
  static const colors = {
    'sage': AppColors.primary,
    'terracotta': Color(0xFFC27A63),
    'ochre': Color(0xFFC99B4E),
    'slate': Color(0xFF6B859E),
    'plum': Color(0xFF8C6D8A),
  };

  static const icons = {
    'leaf': Icons.eco_outlined,
    'coffee': Icons.coffee_outlined,
    'home': Icons.home_outlined,
    'sparkles': Icons.auto_awesome_outlined,
    'pet': Icons.pets_outlined,
    'star': Icons.star_outline,
    'sun': Icons.wb_sunny_outlined,
  };

  final String name;
  final String? avatarCode;
  final double radius;

  const MemberAvatar({
    super.key,
    required this.name,
    this.avatarCode,
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    final choice = AvatarChoice.parse(avatarCode);
    final background = colors[choice.colorKey]!;
    final icon = icons[choice.iconKey];
    final initials = AvatarChoice.initials(name);
    // Keep the selected background in both modes and use a contrasting glyph.
    final foreground =
        ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : const Color(0xFF202020);
    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      foregroundColor: foreground,
      child: icon != null
          ? Icon(icon, size: radius)
          : initials.isEmpty
          ? Icon(Icons.person_outline, size: radius)
          : Text(
              initials,
              style: TextStyle(
                fontSize: radius * 0.72,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}
