import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/services/weather_api.dart';
import 'package:house_duties/services/weather_forecast_cache.dart';

class FakeWeatherService extends WeatherService {
  int calls = 0;
  final List<String> requestedCities = [];

  @override
  Future<List<DayForecast>> fetchForecast(String city) async {
    calls++;
    requestedCities.add(city);

    return [
      DayForecast(
        date: DateTime(2026, 12, 27),
        minTemp: 5,
        maxTemp: 12,
        condition: 'Cloudy',
        hasRain: false,
      ),
    ];
  }
}

void main() {
  late FakeWeatherService weatherService;
  late DateTime currentTime;
  late WeatherForecastCache cache;

  setUp(() {
    weatherService = FakeWeatherService();
    currentTime = DateTime(2026, 12, 26, 12);

    cache = WeatherForecastCache(
      weatherService: weatherService,
      now: () => currentTime,
    );
  });

  test('reuses cached forecast for the same normalized city', () async {
    final first = cache.forecastFor('Rome');
    final second = cache.forecastFor(' ROME ');

    expect(identical(first, second), isTrue);

    await first;

    expect(weatherService.calls, 1);
    expect(weatherService.requestedCities, ['Rome']);
  });

  test('fetches forecasts separately for different cities', () async {
    await cache.forecastFor('Rome');
    await cache.forecastFor('Milan');

    expect(weatherService.calls, 2);
    expect(weatherService.requestedCities, ['Rome', 'Milan']);
  });

  test('refreshes forecast after 15 minutes', () async {
    await cache.forecastFor('Rome');

    currentTime = currentTime.add(const Duration(minutes: 15));

    await cache.forecastFor('Rome');

    expect(weatherService.calls, 2);
  });
}
