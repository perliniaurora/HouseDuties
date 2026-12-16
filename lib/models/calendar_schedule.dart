import '../utils/schedule_dates.dart';
import 'cleaning_shift.dart';

typedef DatedShiftsMap = Map<String, List<CleaningShift>>;

class CalendarScheduleData {
  CalendarScheduleData._();

  static List<CleaningShift> _decodeShifts(Object? raw) {
    if (raw is! List) return [];

    return [
      for (final item in raw)
        if (item is Map)
          CleaningShift.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  static DatedShiftsMap decode(Object? raw) {
    if (raw is! Map) return {};

    return {
      for (final entry in raw.entries)
        if (entry.key is String &&
            ScheduleDates.fromKey(entry.key as String) != null)
          entry.key as String: _decodeShifts(entry.value),
    };
  }

  static Map<String, dynamic> encode(DatedShiftsMap schedule) {
    return {
      for (final entry in schedule.entries)
        entry.key: entry.value.map((shift) => shift.toJson()).toList(),
    };
  }

  static DatedShiftsMap fromLegacy(Object? raw, DateTime week) {
    if (raw is! Map) return {};

    final dates = ScheduleDates.weekDays(week);
    final result = <String, List<CleaningShift>>{};

    for (final date in dates) {
      final shifts = _decodeShifts(raw[ScheduleDates.weekdayName(date)]);

      if (shifts.isNotEmpty) {
        result[ScheduleDates.key(date)] = shifts;
      }
    }

    return result;
  }
}
