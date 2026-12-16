import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/utils/schedule_dates.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/calendar_schedule.dart';

void main() {
  test('Week starts on Monday', () {
    final date = ScheduleDates.startOfWeek(DateTime(2026, 12, 16));

    expect(date, DateTime(2026, 12, 14));
  });

  test('Week can cross into a new year', () {
    final days = ScheduleDates.weekDays(DateTime(2026, 12, 31));

    expect(days.first, DateTime(2026, 12, 28));
    expect(days.last, DateTime(2027, 1, 3));
  });

  test('Monthly calendar contains complete weeks', () {
    final days = ScheduleDates.monthDays(DateTime(2026, 12));

    expect(days.first.weekday, DateTime.monday);
    expect(days.last.weekday, DateTime.sunday);
    expect(days.length % 7, 0);
  });

  test('Rejects an invalid calendar date', () {
    expect(ScheduleDates.fromKey('2026-02-30'), isNull);
  });

  test('Handles shorter months', () {
    expect(
      ScheduleDates.changeMonth(DateTime(2026, 1, 31), 1),
      DateTime(2026, 2, 28),
    );
  });

  test('Legacy shifts retain assignment and completion', () {
    const shift = CleaningShift(
      room: 'Kitchen',
      assignedTo: 'Aurora',
      isCompleted: true,
    );

    final schedule = CalendarScheduleData.fromLegacy({
      'Wednesday': [shift.toJson()],
    }, DateTime(2026, 12, 16));

    expect(schedule['2026-12-16']!.first.room, 'Kitchen');
    expect(schedule['2026-12-16']!.first.assignedTo, 'Aurora');
    expect(schedule['2026-12-16']!.first.isCompleted, isTrue);
    expect(schedule['2026-12-23'], isNull);
  });
}
