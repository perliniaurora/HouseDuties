import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:house_duties/services/weather_api.dart';

void main() {
  test('WeatherException returns its message as string', () {
    const exception = WeatherException('Test error');

    expect(exception.toString(), 'Test error');
  });

  group('WeatherService', () {
    test('throws when API key is missing', () async {
      final service = WeatherService(apiKey: '');

      expect(
        () => service.fetchCurrent('Rome'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.message,
            'message',
            contains('No API key'),
          ),
        ),
      );
    });

    test('fetches current weather successfully', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/data/2.5/weather');
        expect(request.url.queryParameters['q'], 'Rome');
        expect(request.url.queryParameters['units'], 'metric');

        return http.Response('''
          {
            "name": "Rome",
            "main": {
              "temp": 21.6,
              "feels_like": 20.2,
              "humidity": 60
            },
            "wind": {"speed": 5},
            "weather": [
              {"main": "Clear", "description": "clear sky"}
            ]
          }
          ''', 200);
      });

      final service = WeatherService(client: client, apiKey: 'test-key');

      final weather = await service.fetchCurrent('Rome');

      expect(weather.name, 'Rome');
      expect(weather.temp, 22);
      expect(weather.condition, 'Clear');
      expect(weather.description, 'Clear sky');

      client.close();
    });

    test('throws for invalid API key', () async {
      final service = WeatherService(
        client: MockClient((_) async => http.Response('', 401)),
        apiKey: 'test-key',
      );

      await expectLater(
        service.fetchCurrent('Rome'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.message,
            'message',
            'Invalid API key.',
          ),
        ),
      );
    });

    test('throws when city is not found', () async {
      final service = WeatherService(
        client: MockClient((_) async => http.Response('', 404)),
        apiKey: 'test-key',
      );

      await expectLater(
        service.fetchCurrent('Unknown'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.message,
            'message',
            'City "Unknown" not found.',
          ),
        ),
      );
    });

    test('throws when rate limit is exceeded', () async {
      final service = WeatherService(
        client: MockClient((_) async => http.Response('', 429)),
        apiKey: 'test-key',
      );

      await expectLater(
        service.fetchCurrent('Rome'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.message,
            'message',
            'Too many requests. Try again later.',
          ),
        ),
      );
    });

    test('throws for other HTTP errors', () async {
      final service = WeatherService(
        client: MockClient((_) async => http.Response('', 500)),
        apiKey: 'test-key',
      );

      await expectLater(
        service.fetchCurrent('Rome'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.message,
            'message',
            'Weather service unavailable. Try again later.',
          ),
        ),
      );
    });

    test('throws when connection fails', () async {
      final service = WeatherService(
        client: MockClient((_) async {
          throw Exception('Network error');
        }),
        apiKey: 'test-key',
      );

      await expectLater(
        service.fetchCurrent('Rome'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.message,
            'message',
            contains('No connection'),
          ),
        ),
      );
    });

    test('throws when response JSON is invalid', () async {
      final service = WeatherService(
        client: MockClient((_) async => http.Response('not-json', 200)),
        apiKey: 'test-key',
      );

      await expectLater(
        service.fetchCurrent('Rome'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.message,
            'message',
            'Invalid weather data received.',
          ),
        ),
      );
    });

    test('throws when current weather data is invalid', () async {
      final service = WeatherService(
        client: MockClient((_) async => http.Response('{"name":"Rome"}', 200)),
        apiKey: 'test-key',
      );

      await expectLater(
        service.fetchCurrent('Rome'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.message,
            'message',
            'Invalid current weather data.',
          ),
        ),
      );
    });

    test('throws when forecast data is invalid', () async {
      final service = WeatherService(
        client: MockClient(
          (_) async => http.Response('{"list":"invalid"}', 200),
        ),
        apiKey: 'test-key',
      );

      await expectLater(
        service.fetchForecast('Rome'),
        throwsA(
          isA<WeatherException>().having(
            (e) => e.message,
            'message',
            'Invalid forecast data.',
          ),
        ),
      );
    });

    test('fetches forecast successfully', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/data/2.5/forecast');

        return http.Response('''
          {
            "city": {"timezone": 0},
            "list": [
              {
                "dt_txt": "2026-12-27 12:00:00",
                "main": {"temp_min": 8, "temp_max": 15},
                "weather": [{"main": "Clouds"}]
              }
            ]
          }
          ''', 200);
      });

      final service = WeatherService(client: client, apiKey: 'test-key');

      final forecast = await service.fetchForecast('Rome');

      expect(forecast, hasLength(1));
      expect(forecast.first.minTemp, 8);
      expect(forecast.first.maxTemp, 15);
      expect(forecast.first.condition, 'Clouds');

      client.close();
    });
  });
}
