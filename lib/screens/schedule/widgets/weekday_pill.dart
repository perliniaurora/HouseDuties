import 'package:flutter/material.dart';

import '../../../constants/design_tokens.dart';
import '../../../models/cleaning_shift.dart';

class WeekdayPill extends StatelessWidget {
  final String dayName;
  final int? dayNumber;
  final bool showWeekday;
  final bool outsideMonth;
  final bool isSelected;
  final bool isToday;
  final List<CleaningShift> shifts;
  final VoidCallback onTap;

  const WeekdayPill({
    super.key,
    required this.dayName,
    this.dayNumber,
    this.showWeekday = true,
    this.outsideMonth = false,
    required this.isSelected,
    required this.isToday,
    required this.shifts,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final successColor = theme.brightness == Brightness.dark
        ? AppColors.darkSuccess
        : const Color(0xFF047857);

    final hasShifts = shifts.isNotEmpty;
    final allDone = hasShifts && shifts.every((shift) => shift.isCompleted);

    final textColor = isSelected
        ? scheme.onPrimary
        : outsideMonth
        ? scheme.onSurfaceVariant.withValues(alpha: 0.5)
        : scheme.onSurface;

    final dotColor = !hasShifts
        ? Colors.transparent
        : isSelected
        ? scheme.onPrimary
        : allDone
        ? successColor
        : scheme.primary;

    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? scheme.primary
                : isToday
                ? scheme.primaryContainer
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showWeekday)
                Text(
                  dayName.substring(0, 3),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                ),
              if (dayNumber != null)
                Text(
                  '$dayNumber',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              const SizedBox(height: 5),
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
