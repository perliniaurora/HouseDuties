import 'package:flutter/material.dart';

import '../../constants/design_tokens.dart';
import '../../services/weather_api.dart';
import 'widgets/weather_detail_item.dart';
import '../../utils/weather_utils.dart';
import '../../widgets/adaptive_layout.dart';

part 'widgets/current_weather_card.dart';
part 'widgets/forecast_weather_card.dart';

Color _weatherIconColor(BuildContext context, String condition) {
  final brightness = Theme.of(context).brightness;
  return iconForCondition(condition) == Icons.wb_sunny_outlined
      ? AppColors.warningFor(brightness)
      : AppColors.weatherCoolFor(brightness);
}

class WeatherPage extends StatefulWidget {
  final String location;
  final WeatherService? service;

  const WeatherPage({super.key, required this.location, this.service});

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> {
  late final WeatherService _service = widget.service ?? WeatherService();

  Future<Weather>? _currentFuture;
  Future<List<DayForecast>>? _forecastFuture;

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  void _loadWeather() {
    final city = widget.location.trim();
    if (city.isNotEmpty) {
      _currentFuture = _service.fetchCurrent(city);
      _forecastFuture = _service.fetchForecast(city);
    }
  }

  Future<void> _refreshWeather() async {
    final city = widget.location.trim();
    if (city.isEmpty) return;

    final current = _service.fetchCurrent(city);
    final forecast = _service.fetchForecast(city);

    setState(() {
      _currentFuture = current;
      _forecastFuture = forecast;
    });

    await Future.wait([
      current.catchError((_) => throw StateError('refresh')),
      forecast.catchError((_) => <DayForecast>[]),
    ]).catchError((_) => <Object>[]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Weather'),
      ),
      body: _currentFuture == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Card(
                  color: Theme.of(context).cardColor,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_outlined,
                          size: 44,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No location available',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Select a home group with a location to see the weather.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : RefreshIndicator(
              color: Theme.of(context).colorScheme.primary,
              backgroundColor: Theme.of(context).cardColor,
              onRefresh: _refreshWeather,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  Text(
                    'Weather for ${widget.location}',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    'Plan outdoor and indoor chores based on the forecast.',
                    style: TextStyle(
                      fontSize: 15,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),

                  const SizedBox(height: 18),

                  AdaptivePanes(
                    stackedGap: 22,
                    first: _CurrentWeatherCard(future: _currentFuture),
                    second: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '5-Day Forecast',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),

                        const SizedBox(height: 12),
                        _ForecastWeatherCard(future: _forecastFuture),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
