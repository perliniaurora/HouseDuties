import 'package:flutter/material.dart';

import '../../../utils/calendar_member_colors.dart';
import 'calendar_color_dot.dart';

class WeekdayPill extends StatelessWidget {
  final String dayName;
  final int? dayNumber;
  final bool showWeekday;
  final bool outsideMonth;
  final bool isSelected;
  final bool isToday;
  final List<CalendarDayMarker> markers;
  final String? holidayName;
  final VoidCallback onTap;

  const WeekdayPill({
    super.key,
    required this.dayName,
    this.dayNumber,
    this.showWeekday = true,
    this.outsideMonth = false,
    required this.isSelected,
    required this.isToday,
    required this.markers,
    this.holidayName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textColor = isSelected
        ? scheme.onPrimary
        : outsideMonth
        ? scheme.onSurfaceVariant.withValues(alpha: 0.65)
        : scheme.onSurface;
    final visible = markers.take(3).toList();
    final remaining = markers.length - visible.length;

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Tooltip(
        message: [
          '$dayName ${dayNumber ?? ''}'.trim(),
          if (holidayName != null) 'Italian public holiday: $holidayName',
          if (markers.isEmpty) 'No shifts',
          for (final marker in markers) marker.description,
        ].join('\n'),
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
                      color: holidayName != null && !isSelected
                          ? scheme.secondary
                          : textColor,
                      decoration: holidayName == null
                          ? TextDecoration.none
                          : TextDecoration.underline,
                      decorationColor: isSelected
                          ? scheme.onPrimary
                          : scheme.secondary,
                      decorationThickness: 2,
                    ),
                  ),
                const SizedBox(height: 5),
                // Reserve identical space for every day, including empty days.
                SizedBox(
                  height: 24,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 10,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final marker in visible)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 1,
                                  ),
                                  child: CalendarColorDot(
                                    key: ValueKey(marker.id),
                                    color: marker.color,
                                    outline: isSelected
                                        ? scheme.onPrimary
                                        : null,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (remaining > 0)
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '+$remaining',
                              style: TextStyle(fontSize: 10, color: textColor),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
