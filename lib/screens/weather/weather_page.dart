


import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../services/weather_api.dart';

class WeatherPage extends StatefulWidget {
  final String location;

  const WeatherPage({
    super.key,
    required this.location,
  });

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

  static String _capitalize(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return trimmed;
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
  }

  static IconData _iconForCondition(String rawCondition) {
    final value = rawCondition.toLowerCase();
    if (value.contains('thunder') || value.contains('storm')) {
      return Icons.thunderstorm_outlined;
    }
    if (value.contains('rain') ||
        value.contains('drizzle') ||
        value.contains('shower')) {
      return Icons.water_drop_outlined;
    }
    if (value.contains('snow') || value.contains('sleet')) {
      return Icons.ac_unit_outlined;
    }
    if (value.contains('mist') ||
        value.contains('fog') ||
        value.contains('haze')) {
      return Icons.foggy;
    }
    if (value.contains('clear') || value.contains('sun')) {
      return Icons.wb_sunny_outlined;
    }
    return Icons.cloud_outlined;
  }

  static ({IconData icon, String title, String subtitle}) _cleaningTip(
    Weather weather,
  ) {
    final desc = weather.description.toLowerCase();
    final isRainy = desc.contains('rain') ||
        desc.contains('drizzle') ||
        desc.contains('storm') ||
        desc.contains('snow');

    if (isRainy) {
      return (
        icon: Icons.home_outlined,
        title: 'Best for indoor chores',
        subtitle:
            'Rainy conditions — skip windows and balcony, focus on indoor rooms.',
      );
    }

    if (weather.windKmh >= 28) {
      return (
        icon: Icons.air_outlined,
        title: 'Windy outside',
        subtitle:
            'Secure outdoor items and avoid hanging delicate laundry outside.',
      );
    }

    if (weather.humidity >= 80) {
      return (
        icon: Icons.water_outlined,
        title: 'High humidity today',
        subtitle:
            'Floors and laundry may take longer to dry — keep rooms well ventilated.',
      );
    }

    if (weather.temp <= 4) {
      return (
        icon: Icons.ac_unit_outlined,
        title: 'Chilly weather outside',
        subtitle:
            'Cold air — keep openings brief when airing out rooms and prioritize indoor tasks.',
      );
    }

    if (weather.temp >= 32) {
      return (
        icon: Icons.wb_sunny_outlined,
        title: 'Hot day outside',
        subtitle:
            'Avoid peak afternoon heat for outdoor or window chores; tackle them earlier.',
      );
    }

    return (
      icon: Icons.wb_sunny_outlined,
      title: 'Great day for laundry & windows',
      subtitle:
          'Dry weather — ideal for airing out the house, washing windows, or hanging laundry.',
    );
  }

  static bool _isSameCalendarDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.creamBg,
      appBar: AppBar(
        backgroundColor: AppTheme.creamBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Weather',
          style: TextStyle(
            color: AppTheme.inkDark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _currentFuture == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Card(
                  color: AppTheme.cardBg,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: AppTheme.cardBorder),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_outlined,
                          size: 44,
                          color: AppTheme.sageAccent,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No location available',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Select a home group with a location to see the weather.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : RefreshIndicator(
              color: AppTheme.sageAccent,
              backgroundColor: AppTheme.cardBg,
              onRefresh: _refreshWeather,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  Text(
                    'Weather for ${widget.location}',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.inkDark,
                    ),
                  ),

                  const SizedBox(height: 6),

                  const Text(
                    'Plan outdoor and indoor chores based on the forecast.',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppTheme.inkMuted,
                    ),
                  ),

                  const SizedBox(height: 18),

                  // CURRENT WEATHER HERO CARD
                  FutureBuilder<Weather>(
                    future: _currentFuture,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Card(
                          color: AppTheme.cardBg,
                          elevation: 0,
                          margin: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: const BorderSide(color: AppTheme.cardBorder),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              snapshot.error.toString(),
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppTheme.inkMuted,
                              ),
                            ),
                          ),
                        );
                      }

                      if (!snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppTheme.sageAccent,
                            ),
                          ),
                        );
                      }

                      final weather = snapshot.data!;
                      final tip = _cleaningTip(weather);

                      return Card(
                        color: AppTheme.cardBg,
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: const BorderSide(color: AppTheme.cardBorder),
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
                                      color: const Color(0xFFEDE8DF),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Icon(
                                      _iconForCondition(weather.description),
                                      size: 34,
                                      color: AppTheme.sageAccent,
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
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.inkDark,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _capitalize(weather.description),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: AppTheme.inkMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${weather.temp}°',
                                    style: const TextStyle(
                                      fontSize: 42,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.inkDark,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 16),
                              const Divider(
                                height: 1,
                                color: AppTheme.cardBorder,
                              ),
                              const SizedBox(height: 14),

                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  _WeatherDetailItem(
                                    label: 'Feels like',
                                    value: '${weather.feelsLike}°C',
                                  ),
                                  _WeatherDetailItem(
                                    label: 'Humidity',
                                    value: '${weather.humidity}%',
                                  ),
                                  _WeatherDetailItem(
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
                                  color: const Color(0xFFDDF0E2)
                                      .withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      tip.icon,
                                      size: 20,
                                      color: const Color(0xFF3E7A4D),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tip.title,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF3E7A4D),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            tip.subtitle,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.inkDark,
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

                  const Text(
                    '5-Day Forecast',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.inkDark,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 5-DAY FORECAST CARD
                  FutureBuilder<List<DayForecast>>(
                    future: _forecastFuture,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Card(
                          color: AppTheme.cardBg,
                          elevation: 0,
                          margin: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: const BorderSide(color: AppTheme.cardBorder),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              snapshot.error.toString(),
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppTheme.inkMuted,
                              ),
                            ),
                          ),
                        );
                      }

                      if (!snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppTheme.sageAccent,
                            ),
                          ),
                        );
                      }

                      final forecast = snapshot.data!;

                      if (forecast.isEmpty) {
                        return Card(
                          color: AppTheme.cardBg,
                          elevation: 0,
                          margin: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: const BorderSide(color: AppTheme.cardBorder),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(18),
                            child: Text(
                              'No forecast available.',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppTheme.inkMuted,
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
                        color: AppTheme.cardBg,
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: const BorderSide(color: AppTheme.cardBorder),
                        ),
                        child: Column(
                          children: [
                            for (int index = 0;
                                index < forecast.length;
                                index++) ...[
                              if (index > 0)
                                const Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: AppTheme.cardBorder,
                                ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _iconForCondition(
                                        forecast[index].condition,
                                      ),
                                      size: 22,
                                      color: AppTheme.sageAccent,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _isSameCalendarDay(
                                              forecast[index].date,
                                              now,
                                            )
                                                ? 'Today (${forecast[index].date.day}/${forecast[index].date.month})'
                                                : '${weekdays[forecast[index].date.weekday - 1]} ${forecast[index].date.day}/${forecast[index].date.month}',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.inkDark,
                                            ),
                                          ),
                                          Text(
                                            _capitalize(
                                              forecast[index].condition,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.inkMuted,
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
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.inkDark,
                                            ),
                                          ),
                                          TextSpan(
                                            text: ' / ${forecast[index].minTemp}°',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w500,
                                              color: AppTheme.inkMuted,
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

class _WeatherDetailItem extends StatelessWidget {
  final String label;
  final String value;

  const _WeatherDetailItem({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.inkMuted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkDark,
          ),
        ),
      ],
    );
  }
}