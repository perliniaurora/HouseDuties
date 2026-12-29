import 'weather_api.dart';

class WeatherForecastCache {
  final WeatherService _weatherService;
  final DateTime Function() _now;

  WeatherForecastCache({
    WeatherService? weatherService,
    DateTime Function()? now,
  }) : _weatherService = weatherService ?? WeatherService(),
       _now = now ?? DateTime.now;

  final _forecastCache =
      <String, ({DateTime fetchedAt, Future<List<DayForecast>> forecast})>{};

  Future<List<DayForecast>> forecastFor(String city) {
    final key = city.trim().toLowerCase();
    final now = _now();
    final cached = _forecastCache[key];

    if (cached != null &&
        now.difference(cached.fetchedAt) < const Duration(minutes: 15)) {
      return cached.forecast;
    }

    final forecast = _weatherService.fetchForecast(city);

    _forecastCache[key] = (fetchedAt: now, forecast: forecast);

    return forecast;
  }
}
