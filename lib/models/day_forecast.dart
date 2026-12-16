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
