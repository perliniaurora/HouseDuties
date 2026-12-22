import 'dart:convert';

import 'package:http/http.dart' as http;

import '../utils/schedule_dates.dart';

class HolidayException implements Exception {
  const HolidayException();

  @override
  String toString() => 'Italian public holidays are temporarily unavailable.';
}

/// Nager.Holidays community API v4. Only nationwide Italian public holidays.
class HolidayService {
  HolidayService({http.Client? client}) : _client = client;

  final http.Client? _client;
  final _years = <int, Future<Map<String, String>>>{};

  /// Coalesce concurrent requests and reuse successful years for this session.
  /// Failed requests are removed so the user can retry.
  Future<Map<String, String>> forYear(int year) {
    return _years.putIfAbsent(year, () async {
      try {
        final uri = Uri.https('nagerholidays.com', '/api/v4/Holidays/IT/$year');
        final response = await (_client?.get(uri) ?? http.get(uri)).timeout(
          const Duration(seconds: 10),
        );
        if (response.statusCode != 200) throw const HolidayException();
        return decode(response.body, year);
      } catch (_) {
        _years.remove(year);
        throw const HolidayException();
      }
    });
  }

  Future<Map<String, String>> forDates(Iterable<DateTime> dates) async {
    final days = dates.map(ScheduleDates.key).toSet();
    final years = days.map((key) => ScheduleDates.fromKey(key)!.year).toSet();
    final results = await Future.wait(years.map(forYear));
    return Map.unmodifiable({
      for (final result in results)
        for (final entry in result.entries)
          if (days.contains(entry.key)) entry.key: entry.value,
    });
  }

  static Map<String, String> decode(String body, int year) {
    final raw = jsonDecode(body);
    if (raw is! List || raw.isEmpty) throw const HolidayException();

    final names = <String, Set<String>>{};
    for (final item in raw) {
      if (item is! Map ||
          item['countryCode'] != 'IT' ||
          item['date'] is! String ||
          item['name'] is! String ||
          item['nationalHoliday'] is! bool ||
          item['holidayTypes'] is! List) {
        throw const HolidayException();
      }
      final key = item['date'] as String;
      final date = ScheduleDates.fromKey(key);
      final name = (item['name'] as String).trim();
      if (date == null || date.year != year || name.isEmpty) {
        throw const HolidayException();
      }
      if (item['nationalHoliday'] == true &&
          (item['holidayTypes'] as List).contains('Public')) {
        names.putIfAbsent(key, () => <String>{}).add(name);
      }
    }

    // An Italian year without nationwide public holidays is not usable data.
    if (names.isEmpty) throw const HolidayException();
    return Map.unmodifiable({
      for (final entry in names.entries)
        entry.key: (entry.value.toList()..sort()).join(' / '),
    });
  }
}
