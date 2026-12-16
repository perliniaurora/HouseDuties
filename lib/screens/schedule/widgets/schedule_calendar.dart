import 'package:flutter/material.dart';

import '../../../models/calendar_schedule.dart';
import '../../../models/cleaning_shift.dart';
import '../../../utils/schedule_dates.dart';
import 'weekday_pill.dart';

class ScheduleCalendar extends StatelessWidget {
  final DateTime selectedDate;
  final DateTime today;
  final bool monthView;
  final DatedShiftsMap shiftsByDate;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<bool> onViewChanged;
  final ValueChanged<int> onNavigate;
  final VoidCallback onToday;

  const ScheduleCalendar({
    super.key,
    required this.selectedDate,
    required this.today,
    required this.monthView,
    required this.shiftsByDate,
    required this.onDateSelected,
    required this.onViewChanged,
    required this.onNavigate,
    required this.onToday,
  });

  String get _periodLabel {
    if (monthView) {
      return ScheduleDates.monthLabel(selectedDate);
    }

    final days = ScheduleDates.weekDays(selectedDate);
    final first = days.first;
    final last = days.last;

    if (first.month == last.month && first.year == last.year) {
      return '${first.day}-${last.day} '
          '${ScheduleDates.monthLabel(first)}';
    }

    final firstMonth = ScheduleDates.months[first.month - 1].substring(0, 3);
    final lastMonth = ScheduleDates.months[last.month - 1].substring(0, 3);

    if (first.year == last.year) {
      return '${first.day} $firstMonth - ${last.day} $lastMonth ${last.year}';
    }

    return '${first.day} $firstMonth ${first.year} - '
        '${last.day} $lastMonth ${last.year}';
  }

  Widget _dayTile(DateTime date) {
    final dateKey = ScheduleDates.key(date);

    return Expanded(
      child: WeekdayPill(
        key: ValueKey(dateKey),
        dayName: ScheduleDates.weekdayName(date),
        dayNumber: date.day,
        showWeekday: !monthView,
        outsideMonth: monthView && date.month != selectedDate.month,
        isSelected: ScheduleDates.sameDay(date, selectedDate),
        isToday: ScheduleDates.sameDay(date, today),
        shifts: shiftsByDate[dateKey] ?? const <CleaningShift>[],
        onTap: () => onDateSelected(date),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final days = monthView
        ? ScheduleDates.monthDays(selectedDate)
        : ScheduleDates.weekDays(selectedDate);

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Week')),
                  ButtonSegment(value: true, label: Text('Month')),
                ],
                selected: {monthView},
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? scheme.primary
                        : theme.cardColor,
                  ),
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? scheme.onPrimary
                        : scheme.onSurface,
                  ),
                ),
                onSelectionChanged: (selection) {
                  onViewChanged(selection.first);
                },
              ),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: onToday, child: const Text('Today')),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          color: theme.cardColor,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: theme.dividerColor),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: monthView ? 'Previous month' : 'Previous week',
                      onPressed: () => onNavigate(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        _periodLabel,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: monthView ? 'Next month' : 'Next week',
                      onPressed: () => onNavigate(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                if (monthView)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        for (final name in ScheduleDates.weekdays)
                          Expanded(
                            child: Text(
                              name.substring(0, 3),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                for (var index = 0; index < days.length; index += 7)
                  Row(
                    children: [
                      for (final date in days.skip(index).take(7))
                        _dayTile(date),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
