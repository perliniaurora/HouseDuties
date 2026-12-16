class ScheduleDates {
  ScheduleDates._();

  static const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static DateTime dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static DateTime addDays(DateTime date, int days) {
    return DateTime(date.year, date.month, date.day + days);
  }

  static DateTime startOfWeek(DateTime date) {
    return addDays(date, 1 - date.weekday);
  }

  static String key(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  static DateTime? fromKey(String value) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      return null;
    }

    final date = DateTime.tryParse(value);

    if (date == null || key(date) != value) {
      return null;
    }

    return dateOnly(date);
  }

  static bool sameDay(DateTime first, DateTime second) {
    return key(first) == key(second);
  }

  static List<DateTime> weekDays(DateTime date) {
    final monday = startOfWeek(date);

    return List.generate(7, (index) => addDays(monday, index));
  }

  static List<DateTime> monthDays(DateTime date) {
    final first = DateTime(date.year, date.month);
    final start = startOfWeek(first);
    final count = DateTime(date.year, date.month + 1, 0).day;
    final cells = ((first.weekday - 1 + count + 6) ~/ 7) * 7;

    return List.generate(cells, (index) => addDays(start, index));
  }

  static DateTime changeMonth(DateTime date, int offset) {
    final target = DateTime(date.year, date.month + offset);
    final lastDay = DateTime(target.year, target.month + 1, 0).day;

    return DateTime(
      target.year,
      target.month,
      date.day > lastDay ? lastDay : date.day,
    );
  }

  static String weekdayName(DateTime date) {
    return weekdays[date.weekday - 1];
  }

  static String monthLabel(DateTime date) {
    return '${months[date.month - 1]} ${date.year}';
  }

  static String dayLabel(DateTime date) {
    return '${weekdayName(date)}, ${date.day} ${months[date.month - 1]}';
  }
}
