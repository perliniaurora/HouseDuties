import 'dart:convert';

import 'package:http/http.dart' as http;

class WeatherException implements Exception {
  final String message;

  const WeatherException(this.message);

  @override
  String toString() => message;
}

class Weather {
  final String name;
  final String condition;
  final String description;
  final int temp;
  final int feelsLike;
  final int humidity;
  final int windKmh;

  const Weather({
    required this.name,
    required this.condition,
    required this.description,
    required this.temp,
    required this.feelsLike,
    required this.humidity,
    required this.windKmh,
  });

  factory Weather.fromJson(Map<String, dynamic> json) {
    final main = json['main'] as Map<String, dynamic>;
    final wind = json['wind'] as Map<String, dynamic>;
    final weather =
        (json['weather'] as List<dynamic>).first as Map<String, dynamic>;

    final description = weather['description'] as String;

    return Weather(
      name: json['name'] as String,
      condition: weather['main'] as String,
      description: description.isEmpty
          ? description
          : description[0].toUpperCase() + description.substring(1),
      temp: (main['temp'] as num).round(),
      feelsLike: (main['feels_like'] as num).round(),
      humidity: (main['humidity'] as num).round(),
      windKmh: ((wind['speed'] as num) * 3.6).round(),
    );
  }
}

class DayForecast {
  final DateTime date;
  final int minTemp;
  final int maxTemp;
  final String condition;

  final bool hasRain;
  final DateTime? firstRainAtUtc;

  const DayForecast({
    this.hasRain = false,
    this.firstRainAtUtc,
    required this.date,
    required this.minTemp,
    required this.maxTemp,
    required this.condition,
  });
}

List<DayForecast> forecastFromJson(Map<String, dynamic> json) {
  final entries = json['list'] as List<dynamic>;
  final grouped = <String, List<Map<String, dynamic>>>{};

  for (final item in entries) {
    final entry = item as Map<String, dynamic>;
    final offset =
        ((json['city'] as Map<String, dynamic>?)?['timezone'] as num?)
            ?.toInt() ?? 0;

    final localTime = DateTime.parse(
      '${entry['dt_txt']}Z',
    ).add(Duration(seconds: offset));

    final date = localTime.toIso8601String().substring(0, 10);

    grouped.putIfAbsent(date, () => []).add(entry);
  }

  final result = <DayForecast>[];

  for (final date in grouped.keys.take(5)) {
    final items = grouped[date]!;

    final minimum = items
        .map((item) =>
            ((item['main'] as Map<String, dynamic>)['temp_min'] as num))
        .reduce((a, b) => a < b ? a : b);

    final maximum = items
        .map((item) =>
            ((item['main'] as Map<String, dynamic>)['temp_max'] as num))
        .reduce((a, b) => a > b ? a : b);

    final midday = items.reduce((a, b) {
      final hourA = DateTime.parse(a['dt_txt'] as String).hour;
      final hourB = DateTime.parse(b['dt_txt'] as String).hour;

      return (hourA - 12).abs() <= (hourB - 12).abs() ? a : b;
    });

    final weather =
        (midday['weather'] as List<dynamic>).first as Map<String, dynamic>;

    final rainTimes = <DateTime>[];

    for (final item in items) {
      final conditions = item['weather'] as List<dynamic>;

      final rainy = conditions.any((condition) {
        final main = condition['main'];

        return main == 'Rain' ||
            main == 'Drizzle' ||
            main == 'Thunderstorm';
      });

      if (rainy) {
        rainTimes.add(
          DateTime.parse('${item['dt_txt']}Z'),
        );
      }
    }

    rainTimes.sort();

    result.add(
      DayForecast(
        date: DateTime.parse(date),
        minTemp: minimum.round(),
        maxTemp: maximum.round(),
        condition: weather['main'] as String,
        firstRainAtUtc:
            rainTimes.isEmpty ? null : rainTimes.first,
        hasRain: items.any((item) {
          final conditions = item['weather'] as List<dynamic>;

          return conditions.any((condition) {
            final main = condition['main'];

            return main == 'Rain' ||
                main == 'Drizzle' ||
                main == 'Thunderstorm';
          });
        }),
      ),
    );
  }

  return result;
}

class WeatherService {
  static const String _apiKey =
      String.fromEnvironment('OPENWEATHER_API_KEY');

  Future<Map<String, dynamic>> _get(String path, String city) async {
    if (_apiKey.isEmpty || _apiKey == 'YOUR_KEY') {
      throw const WeatherException(
        'No API key. Run with --dart-define-from-file=dart_define.json',
      );
    }

    final uri = Uri.https(
      'api.openweathermap.org',
      path,
      {
        'q': city,
        'units': 'metric',
        'appid': _apiKey,
      },
    );

    late http.Response response;

    try {
      response = await http.get(uri).timeout(
        const Duration(seconds: 15),
      );
    } catch (_) {
      throw const WeatherException(
        'No connection. Check the internet and try again.',
      );
    }

    if (response.statusCode == 401) {
      throw const WeatherException('Invalid API key.');
    }

    if (response.statusCode == 404) {
      throw WeatherException('City "$city" not found.');
    }

    if (response.statusCode == 429) {
      throw const WeatherException(
        'Too many requests. Try again later.',
      );
    }

    if (response.statusCode != 200) {
      throw const WeatherException(
        'Weather service unavailable. Try again later.',
      );
    }

    try {
      final data = jsonDecode(response.body);
      return data as Map<String, dynamic>;
    } catch (_) {
      throw const WeatherException(
        'Invalid weather data received.',
      );
    }
  }

  Future<Weather> fetchCurrent(String city) async {
    final json = await _get('/data/2.5/weather', city);

    try {
      return Weather.fromJson(json);
    } catch (_) {
      throw const WeatherException(
        'Invalid current weather data.',
      );
    }
  }

  Future<List<DayForecast>> fetchForecast(String city) async {
    final json = await _get('/data/2.5/forecast', city);

    try {
      return forecastFromJson(json);
    } catch (_) {
      throw const WeatherException(
        'Invalid forecast data.',
      );
    }
  }
}
