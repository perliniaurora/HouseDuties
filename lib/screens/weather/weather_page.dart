import 'package:flutter/material.dart';

import '../../constants/design_tokens.dart';
import '../../services/weather_api.dart';
import 'widgets/weather_detail_item.dart';
import '../../utils/weather_utils.dart';

class WeatherPage extends StatefulWidget {
  final String location;

  const WeatherPage({super.key, required this.location});

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> {
  final WeatherService _service = WeatherService();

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

  Color _weatherIconColor(BuildContext context, String condition) {
    final brightness = Theme.of(context).brightness;
    return iconForCondition(condition) == Icons.wb_sunny_outlined
        ? AppColors.warningFor(brightness)
        : AppColors.weatherCoolFor(brightness);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final successColor = AppColors.successFor(theme.brightness);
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

                  // CURRENT WEATHER HERO CARD
                  FutureBuilder<Weather>(
                    future: _currentFuture,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Card(
                          color: Theme.of(context).cardColor,
                          elevation: 0,
                          margin: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: Theme.of(context).dividerColor,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              snapshot.error.toString(),
                              style: TextStyle(
                                fontSize: 14,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      }

                      if (!snapshot.hasData) {
                        return Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        );
                      }

                      final weather = snapshot.data!;
                      final tip = cleaningTip(weather);

                      return Card(
                        color: Theme.of(context).cardColor,
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color:
                                          iconForCondition(
                                                weather.description,
                                              ) ==
                                              Icons.wb_sunny_outlined
                                          ? scheme.secondaryContainer
                                          : scheme.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Icon(
                                      iconForCondition(weather.description),
                                      size: 34,
                                      color: _weatherIconColor(
                                        context,
                                        weather.description,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          weather.name,
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurface,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          capitalize(weather.description),
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${weather.temp}°',
                                    style: TextStyle(
                                      fontSize: 42,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 16),
                              Divider(
                                height: 1,
                                color: Theme.of(context).dividerColor,
                              ),
                              const SizedBox(height: 14),

                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  WeatherDetailItem(
                                    label: 'Feels like',
                                    value: '${weather.feelsLike}°C',
                                  ),
                                  WeatherDetailItem(
                                    label: 'Humidity',
                                    value: '${weather.humidity}%',
                                  ),
                                  WeatherDetailItem(
                                    label: 'Wind',
                                    value: '${weather.windKmh} km/h',
                                  ),
                                ],
                              ),

                              const SizedBox(height: 16),

                              // HOUSEDUTIES CHORE TIP
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.successContainerFor(
                                    theme.brightness,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      tip.icon,
                                      size: 20,
                                      color: successColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tip.title,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: successColor,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            tip.subtitle,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 22),

                  Text(
                    '5-Day Forecast',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 5-DAY FORECAST CARD
                  FutureBuilder<List<DayForecast>>(
                    future: _forecastFuture,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Card(
                          color: Theme.of(context).cardColor,
                          elevation: 0,
                          margin: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: Theme.of(context).dividerColor,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              snapshot.error.toString(),
                              style: TextStyle(
                                fontSize: 14,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      }

                      if (!snapshot.hasData) {
                        return Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        );
                      }

                      final forecast = snapshot.data!;

                      if (forecast.isEmpty) {
                        return Card(
                          color: Theme.of(context).cardColor,
                          elevation: 0,
                          margin: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: Theme.of(context).dividerColor,
                            ),
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(18),
                            child: Text(
                              'No forecast available.',
                              style: TextStyle(
                                fontSize: 14,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      }

                      const weekdays = [
                        'Monday',
                        'Tuesday',
                        'Wednesday',
                        'Thursday',
                        'Friday',
                        'Saturday',
                        'Sunday',
                      ];
                      final now = DateTime.now();

                      return Card(
                        color: Theme.of(context).cardColor,
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        child: Column(
                          children: [
                            for (
                              int index = 0;
                              index < forecast.length;
                              index++
                            ) ...[
                              if (index > 0)
                                Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: Theme.of(context).dividerColor,
                                ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      iconForCondition(
                                        forecast[index].condition,
                                      ),
                                      size: 22,
                                      color: _weatherIconColor(
                                        context,
                                        forecast[index].condition,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isSameCalendarDay(
                                                  forecast[index].date,
                                                  now,
                                                )
                                                ? 'Today (${forecast[index].date.day}/${forecast[index].date.month})'
                                                : '${weekdays[forecast[index].date.weekday - 1]} ${forecast[index].date.day}/${forecast[index].date.month}',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                            ),
                                          ),
                                          Text(
                                            capitalize(
                                              forecast[index].condition,
                                            ),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    RichText(
                                      text: TextSpan(
                                        style: const TextStyle(fontSize: 14),
                                        children: [
                                          TextSpan(
                                            text: '${forecast[index].maxTemp}°',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                            ),
                                          ),
                                          TextSpan(
                                            text:
                                                ' / ${forecast[index].minTemp}°',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w500,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }
}
