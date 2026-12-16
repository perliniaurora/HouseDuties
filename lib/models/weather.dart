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
