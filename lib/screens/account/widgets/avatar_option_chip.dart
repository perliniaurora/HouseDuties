import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';

class AvatarOptionChip extends StatelessWidget {
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  const AvatarOptionChip({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFDDF0E2) : AppTheme.creamBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.sageAccent : AppTheme.cardBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: child,
      ),
    );
  }
}
