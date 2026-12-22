import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/services/holiday_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> holiday(
  String date, {
  String name = 'Holiday',
  bool national = true,
  List<String> types = const ['Public'],
}) => {
  'date': date,
  'name': name,
  'countryCode': 'IT',
  'nationalHoliday': national,
  'subdivisionCodes': national ? null : ['IT-62'],
  'holidayTypes': types,
};

void main() {
  test('v4 selects nationwide public holidays only', () {
    final data = HolidayService.decode(
      jsonEncode([
        holiday('2026-12-25', name: 'Christmas Day'),
        holiday('2026-06-29', national: false),
        holiday('2026-12-24', types: ['Observance']),
      ]),
      2026,
    );
    expect(data, {'2026-12-25': 'Christmas Day'});
    expect(() => data.clear(), throwsUnsupportedError);
  });

  test('invalid date or missing required fields fails safely', () {
    expect(
      () => HolidayService.decode(jsonEncode([holiday('2026-02-30')]), 2026),
      throwsA(isA<HolidayException>()),
    );
    expect(
      () => HolidayService.decode('[{"date":"2026-12-25"}]', 2026),
      throwsA(isA<HolidayException>()),
    );
    expect(
      () => HolidayService.decode('[]', 2026),
      throwsA(isA<HolidayException>()),
    );
  });

  test('coalesces requests and fetches each year at a year boundary', () async {
    final paths = <String>[];
    final client = MockClient((req) async {
      expect(req.url.host, 'nagerholidays.com');
      paths.add(req.url.path);
      final year = req.url.pathSegments.last;
      return http.Response(
        jsonEncode([
          holiday('${year}-01-01', name: 'New Year'),
          holiday('${year}-12-25', name: 'Christmas Day'),
        ]),
        200,
      );
    });
    final service = HolidayService(client: client);
    final first = service.forYear(2026);
    final second = service.forYear(2026);
    expect(identical(first, second), isTrue);
    await first;
    final dates = await service.forDates([
      DateTime(2026, 12, 31),
      DateTime(2027, 1, 1),
    ]);
    expect(dates, {'2027-01-01': 'New Year'});
    expect(paths, ['/api/v4/Holidays/IT/2026', '/api/v4/Holidays/IT/2027']);
  });

  test(
    'API failure is not cached and does not become an empty calendar',
    () async {
      var count = 0;
      final client = MockClient((_) async {
        count++;
        if (count == 1) return http.Response('Unavailable', 503);
        return http.Response(jsonEncode([holiday('2026-12-25')]), 200);
      });
      final service = HolidayService(client: client);
      await expectLater(
        service.forYear(2026),
        throwsA(isA<HolidayException>()),
      );
      expect(await service.forYear(2026), {'2026-12-25': 'Holiday'});
      expect(count, 2);
    },
  );
}
