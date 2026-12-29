import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather.dart';
import '../models/day_forecast.dart';

export '../models/weather.dart';
export '../models/day_forecast.dart';

class WeatherException implements Exception {
  final String message;

  const WeatherException(this.message);

  @override
  String toString() => message;
}

class WeatherService {
  WeatherService({http.Client? client, String? apiKey})
    : _client = client,
      _apiKey = apiKey ?? const String.fromEnvironment('OPENWEATHER_API_KEY');

  final http.Client? _client;
  final String _apiKey;

  Future<Map<String, dynamic>> _get(String path, String city) async {
    if (_apiKey.isEmpty || _apiKey == 'YOUR_KEY') {
      throw const WeatherException(
        'No API key. Run with --dart-define-from-file=dart_define.json',
      );
    }

    final uri = Uri.https('api.openweathermap.org', path, {
      'q': city,
      'units': 'metric',
      'appid': _apiKey,
    });

    late http.Response response;

    try {
      response = await (_client?.get(uri) ?? http.get(uri)).timeout(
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
      throw const WeatherException('Too many requests. Try again later.');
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
      throw const WeatherException('Invalid weather data received.');
    }
  }

  Future<Weather> fetchCurrent(String city) async {
    final json = await _get('/data/2.5/weather', city);

    try {
      return Weather.fromJson(json);
    } catch (_) {
      throw const WeatherException('Invalid current weather data.');
    }
  }

  Future<List<DayForecast>> fetchForecast(String city) async {
    final json = await _get('/data/2.5/forecast', city);

    try {
      return forecastFromJson(json);
    } catch (_) {
      throw const WeatherException('Invalid forecast data.');
    }
  }
}
