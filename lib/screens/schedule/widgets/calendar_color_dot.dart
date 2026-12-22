import 'package:flutter/material.dart';

/// Small assignment marker, independent of the app's primary colour.
class CalendarColorDot extends StatelessWidget {
  final Color color;
  final Color? outline;
  final double size;

  const CalendarColorDot({
    super.key,
    required this.color,
    this.outline,
    this.size = 9,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: outline == null ? null : Border.all(color: outline!, width: 1),
    ),
  );
}
