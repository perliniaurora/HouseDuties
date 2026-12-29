import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/weather.dart';

void main() {
  group('Weather.fromJson', () {
    test('converts JSON fields and rounds numeric values correctly', () {
      final weather = Weather.fromJson({
        'name': 'Rome',
        'main': {'temp': 18.6, 'feels_like': 17.4, 'humidity': 65.7},
        'wind': {'speed': 5.0},
        'weather': [
          {'main': 'Clouds', 'description': 'scattered clouds'},
        ],
      });

      expect(weather.name, 'Rome');
      expect(weather.condition, 'Clouds');
      expect(weather.description, 'Scattered clouds');
      expect(weather.temp, 19);
      expect(weather.feelsLike, 17);
      expect(weather.humidity, 66);
      expect(weather.windKmh, 18);
    });

    test('preserves an empty weather description', () {
      final weather = Weather.fromJson({
        'name': 'Milan',
        'main': {'temp': 20, 'feels_like': 20, 'humidity': 50},
        'wind': {'speed': 2},
        'weather': [
          {'main': 'Clear', 'description': ''},
        ],
      });

      expect(weather.description, '');
    });
  });
}
