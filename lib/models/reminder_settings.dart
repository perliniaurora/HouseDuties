// DAILY REMINDER SETTINGS
class ReminderSettings {
  final bool reminder;
  final bool weatherAlerts;

  const ReminderSettings({
    this.reminder = false,
    this.weatherAlerts = false,
  });

  ReminderSettings copyWith({
    bool? reminder,
    bool? weatherAlerts,
  }) {
    return ReminderSettings(
      reminder: reminder ?? this.reminder,
      weatherAlerts: weatherAlerts ?? this.weatherAlerts,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'reminder': reminder,
      'weatherAlerts': weatherAlerts,
    };
  }

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    return ReminderSettings(
      reminder: json['reminder'] as bool? ?? false,
      weatherAlerts: json['weatherAlerts'] as bool? ??
          json['reminder'] as bool? ??
          false,
    );
  }
}
