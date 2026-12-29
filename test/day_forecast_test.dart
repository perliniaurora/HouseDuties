import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/day_forecast.dart';

void main() {
  Map<String, dynamic> entry(
    String date, {
    num min = 10,
    num max = 20,
    String condition = 'Clear',
  }) {
    return {
      'dt_txt': date,
      'main': {'temp_min': min, 'temp_max': max},
      'weather': [
        {'main': condition},
      ],
    };
  }

  Map<String, dynamic> response(
    List<Map<String, dynamic>> entries, {
    int timezone = 0,
  }) {
    return {
      'city': {'timezone': timezone},
      'list': entries,
    };
  }

  group('DayForecast', () {
    test('uses daily minimum, maximum and condition closest to midday', () {
      final result = forecastFromJson(
        response([
          entry('2026-12-26 06:00:00', min: 8.2, max: 15.4),
          entry(
            '2026-12-26 12:00:00',
            min: 10.6,
            max: 21.7,
            condition: 'Clouds',
          ),
          entry('2026-12-26 18:00:00', min: 7.3, max: 19.2, condition: 'Rain'),
        ]),
      );

      expect(result, hasLength(1));
      expect(result.first.date, DateTime(2026, 12, 26));
      expect(result.first.minTemp, 7);
      expect(result.first.maxTemp, 22);
      expect(result.first.condition, 'Clouds');
      expect(result.first.hasRain, isTrue);
    });

    test('detects rain, drizzle and thunderstorms', () {
      final result = forecastFromJson(
        response([
          entry('2026-12-26 06:00:00', condition: 'Drizzle'),
          entry('2026-12-26 12:00:00', condition: 'Rain'),
          entry('2026-12-26 18:00:00', condition: 'Thunderstorm'),
        ]),
      );

      expect(result.single.hasRain, isTrue);
      expect(result.single.firstRainAtUtc, DateTime.utc(2026, 12, 26, 6));
    });

    test('returns null firstRainAtUtc when there is no precipitation', () {
      final result = forecastFromJson(
        response([
          entry('2026-12-26 06:00:00', condition: 'Clear'),
          entry('2026-12-26 12:00:00', condition: 'Clouds'),
          entry('2026-12-26 18:00:00', condition: 'Mist'),
        ]),
      );

      expect(result.single.hasRain, isFalse);
      expect(result.single.firstRainAtUtc, isNull);
    });

    test('sorts rain times and returns the earliest UTC occurrence', () {
      final result = forecastFromJson(
        response([
          entry('2026-12-26 18:00:00', condition: 'Thunderstorm'),
          entry('2026-12-26 06:00:00', condition: 'Drizzle'),
          entry('2026-12-26 15:00:00', condition: 'Rain'),
        ]),
      );

      expect(result.single.firstRainAtUtc, DateTime.utc(2026, 12, 26, 6));
    });

    test('applies city timezone when grouping entries by local date', () {
      final result = forecastFromJson(
        response([
          entry('2026-12-26 23:00:00'),
          entry('2026-12-27 01:00:00'),
        ], timezone: 7200),
      );

      expect(result, hasLength(1));
      expect(result.single.date, DateTime(2026, 12, 27));
    });

    test('returns at most five forecast days', () {
      final entries = [
        for (var day = 26; day <= 31; day++) entry('2026-12-$day 12:00:00'),
      ];

      final result = forecastFromJson(response(entries));

      expect(result, hasLength(5));
      expect(result.map((forecast) => forecast.date.day).toList(), [
        26,
        27,
        28,
        29,
        30,
      ]);
    });
  });

  test('DayForecast uses default precipitation values', () {
    final forecast = DayForecast(
      date: DateTime(2026, 12, 26),
      minTemp: 5,
      maxTemp: 12,
      condition: 'Clear',
    );

    expect(forecast.hasRain, isFalse);
    expect(forecast.firstRainAtUtc, isNull);
  });
}
