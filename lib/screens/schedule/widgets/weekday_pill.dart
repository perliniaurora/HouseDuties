import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../models/cleaning_shift.dart';

class WeekdayPill extends StatelessWidget {
  final String dayName;
  final bool isSelected;
  final bool isToday;
  final List<CleaningShift> shifts;
  final VoidCallback onTap;

  const WeekdayPill({
    super.key,
    required this.dayName,
    required this.isSelected,
    required this.isToday,
    required this.shifts,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shortLabel = dayName.substring(0, 3);
    final hasShifts = shifts.isNotEmpty;
    final allDone =
        hasShifts && shifts.every((shift) => shift.isCompleted);

    Color dotColor;
    if (!hasShifts) {
      dotColor = Colors.transparent;
    } else if (isSelected) {
      dotColor = Colors.white;
    } else if (allDone) {
      dotColor = const Color(0xFF3E7A4D);
    } else {
      dotColor = AppTheme.sageAccent;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.sageAccent
                : isToday
                    ? const Color(0xFFEDE8DF)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                shortLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected || isToday
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : AppTheme.inkDark,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
