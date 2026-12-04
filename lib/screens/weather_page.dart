import 'package:flutter/material.dart';

import '../weather_api.dart';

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

    final city = widget.location.trim();

    if (city.isNotEmpty) {
      _currentFuture = _service.fetchCurrent(city);
      _forecastFuture = _service.fetchForecast(city);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weather'),
      ),
      body: _currentFuture == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Select a home group with a location to see the weather.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Weather for ${widget.location}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),

                const SizedBox(height: 16),

                // CURRENT WEATHER: Lab 3 - FutureBuilder
                FutureBuilder<Weather>(
                  future: _currentFuture,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            snapshot.error.toString(),
                          ),
                        ),
                      );
                    }

                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }

                    final weather = snapshot.data!;

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.cloud_outlined,
                              size: 48,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              weather.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${weather.temp}°C',
                              style: Theme.of(context)
                                  .textTheme
                                  .displayMedium,
                            ),
                            Text(weather.description),
                            const SizedBox(height: 16),
                            Text(
                              'Feels like: ${weather.feelsLike}°C',
                            ),
                            Text(
                              'Humidity: ${weather.humidity}%',
                            ),
                            Text(
                              'Wind: ${weather.windKmh} km/h',
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 24),

                Text(
                  '5-Day Forecast',
                  style: Theme.of(context).textTheme.titleLarge,
                ),

                const SizedBox(height: 12),

                // FORECAST: Lab 3 - FutureBuilder
                FutureBuilder<List<DayForecast>>(
                  future: _forecastFuture,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            snapshot.error.toString(),
                          ),
                        ),
                      );
                    }

                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }

                    final forecast = snapshot.data!;

                    if (forecast.isEmpty) {
                      return const Text(
                        'No forecast available.',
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

                    return Column(
                      children: forecast.map((day) {
                        final weekday =
                            weekdays[day.date.weekday - 1];

                        return Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.cloud_outlined,
                            ),
                            title: Text(
                              '$weekday ${day.date.day}/${day.date.month}',
                            ),
                            subtitle: Text(day.condition),
                            trailing: Text(
                              '${day.minTemp}° / ${day.maxTemp}°',
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
    );
  }
}
