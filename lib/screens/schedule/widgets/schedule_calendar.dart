import 'package:flutter/material.dart';

import '../../../models/calendar_schedule.dart';
import '../../../models/cleaning_shift.dart';
import '../../../models/group_member.dart';
import '../../../utils/calendar_member_colors.dart';
import 'calendar_color_dot.dart';
import '../../../utils/schedule_dates.dart';
import 'weekday_pill.dart';

class ScheduleCalendar extends StatelessWidget {
  final DateTime selectedDate;
  final DateTime today;
  final bool monthView;
  final DatedShiftsMap shiftsByDate;
  final List<GroupMember> members;
  final Map<String, Set<String>> absencesByDate;
  final Map<String, String> holidays;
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
    required this.members,
    required this.absencesByDate,
    this.holidays = const {},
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

  Widget _dayTile(DateTime date, List<CalendarDayMarker> markers) {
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
        markers: markers,
        holidayName: holidays[dateKey],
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

    final colors = CalendarMemberColors.forMembers(members, theme.brightness);
    final markers = {
      for (final date in days)
        ScheduleDates.key(date): CalendarMemberColors.markersForDay(
          shifts:
              shiftsByDate[ScheduleDates.key(date)] ?? const <CleaningShift>[],
          members: members,
          colors: colors,
          absent: absencesByDate[ScheduleDates.key(date)] ?? const <String>{},
          neutral: scheme.onSurfaceVariant,
        ),
    };
    final legend = <String, CalendarDayMarker>{
      // Keep overflow-month dots labelled too.
      for (final day in markers.values)
        for (final marker in day) marker.id: marker,
    };
    final legendItems = legend.values.toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));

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
                        _dayTile(date, markers[ScheduleDates.key(date)]!),
                    ],
                  ),
                if (days.any(
                  (date) => holidays.containsKey(ScheduleDates.key(date)),
                ))
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Underlined dates: Italian public holidays',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (legendItems.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Divider(color: theme.dividerColor, height: 1),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 8,
                      children: [
                        for (final marker in legendItems)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CalendarColorDot(color: marker.color, size: 12),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  marker.label,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
