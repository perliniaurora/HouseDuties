import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/reminder_settings.dart';

void main() {
  group('ReminderSettings', () {
    test('uses false defaults', () {
      const settings = ReminderSettings();

      expect(settings.reminder, isFalse);
      expect(settings.weatherAlerts, isFalse);
    });

    test('copies settings without changing unspecified values', () {
      const original = ReminderSettings(reminder: true, weatherAlerts: false);

      final copy = original.copyWith(weatherAlerts: true);

      expect(copy.reminder, isTrue);
      expect(copy.weatherAlerts, isTrue);
      expect(original.weatherAlerts, isFalse);
    });

    test('serializes both settings', () {
      const settings = ReminderSettings(reminder: true, weatherAlerts: true);

      expect(settings.toJson(), {'reminder': true, 'weatherAlerts': true});
    });

    test('deserializes both settings', () {
      final settings = ReminderSettings.fromJson({
        'reminder': true,
        'weatherAlerts': false,
      });

      expect(settings.reminder, isTrue);
      expect(settings.weatherAlerts, isFalse);
    });

    test('uses reminder as fallback for missing weatherAlerts', () {
      final settings = ReminderSettings.fromJson({'reminder': true});

      expect(settings.reminder, isTrue);
      expect(settings.weatherAlerts, isTrue);
    });

    test('uses false defaults for empty json', () {
      final settings = ReminderSettings.fromJson({});

      expect(settings.reminder, isFalse);
      expect(settings.weatherAlerts, isFalse);
    });

    test('supports serialization round trip', () {
      const original = ReminderSettings(reminder: false, weatherAlerts: true);

      final restored = ReminderSettings.fromJson(original.toJson());

      expect(restored.reminder, original.reminder);
      expect(restored.weatherAlerts, original.weatherAlerts);
    });
  });
}
