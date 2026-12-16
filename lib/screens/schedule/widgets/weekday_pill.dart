import 'package:flutter/material.dart';

import '../../../constants/design_tokens.dart';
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
    final successColor = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSuccess
        : const Color(0xFF047857);
    final shortLabel = dayName.substring(0, 3);
    final hasShifts = shifts.isNotEmpty;
    final allDone = hasShifts && shifts.every((shift) => shift.isCompleted);

    Color dotColor;
    if (!hasShifts) {
      dotColor = Colors.transparent;
    } else if (isSelected) {
      dotColor = Theme.of(context).colorScheme.onPrimary;
    } else if (allDone) {
      dotColor = successColor;
    } else {
      dotColor = Theme.of(context).colorScheme.primary;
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
                ? Theme.of(context).colorScheme.primary
                : isToday
                ? Theme.of(context).colorScheme.surfaceContainerHighest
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
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurface,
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
