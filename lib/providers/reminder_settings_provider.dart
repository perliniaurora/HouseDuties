import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cleaning_shift.dart';
import '../models/reminder_settings.dart';
import '../services/notifications.dart';
import '../services/weather_api.dart';
import 'account_profile_provider.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';
import 'session_providers.dart';
import 'weekly_schedule_provider.dart';

class ReminderSettingsNotifier extends Notifier<ReminderSettings> {
  final _weatherService = WeatherService();

  final _forecastCache = <
      String,
      ({DateTime fetchedAt, Future<List<DayForecast>> forecast})
  >{};

  int _weatherCheckVersion = 0;
  int _generalRainVersion = 0;
  bool _weatherSuspended = false;

  bool _isAssignedToCurrentUser(CleaningShift shift) {
    final currentUid = ref.read(currentUserIdProvider).trim();
    if (shift.assignedToUid.trim().isNotEmpty) {
      return currentUid.isNotEmpty &&
          shift.assignedToUid.trim() == currentUid;
    }

    final profileName =
        ref.read(accountProfileProvider).name.trim().toLowerCase();
    return profileName.isNotEmpty &&
        shift.assignedTo.trim().toLowerCase() == profileName;
  }

  Future<bool> setWeatherAlerts(bool on) async {
    final reminders = ref.read(reminderServiceProvider);

    if (on && !await reminders.requestPermission()) {
      return false;
    }

    if (!ref.mounted) return false;

    state = state.copyWith(weatherAlerts: on);

    if (on) {
      _weatherSuspended = false;

      unawaited(refreshGeneralRainAlerts());
      unawaited(_checkWeatherReminders(++_weatherCheckVersion));
    } else {
      ++_generalRainVersion;
      ++_weatherCheckVersion;

      await reminders.cancelGeneralRainAlerts();
    }

    return true;
  }

  Future<void> stopWeatherAlertsForSession() async {
    _weatherSuspended = true;
    ++_generalRainVersion;
    ++_weatherCheckVersion;

    await ref.read(reminderServiceProvider)
        .cancelGeneralRainAlerts();
  }

  void refreshWeatherAlerts() {
    if (!state.weatherAlerts || _weatherSuspended) return;

    unawaited(refreshGeneralRainAlerts());
    unawaited(_checkWeatherReminders(++_weatherCheckVersion));
  }

  void resumeWeatherAlertsForSession() {
    _weatherSuspended = false;
    refreshWeatherAlerts();
  }

  Future<void> refreshGeneralRainAlerts() async {
    final version = ++_generalRainVersion;

    if (!state.weatherAlerts || _weatherSuspended) return;

    try {
      final groups = ref.read(homeGroupsProvider).groups;
      final storage = ref.read(storageProvider);
      final reminders = ref.read(reminderServiceProvider);

      final cities = <String, String>{};

      for (final group in groups) {
        final city = group.location.trim();

        if (group.id.isNotEmpty && city.isNotEmpty) {
          cities[city.toLowerCase()] = city;
        }
      }

      final saved = storage.read('generalRainAlertTimes');

      final previousTimes = <String, String>{
        if (saved is Map)
          for (final entry in saved.entries)
            if (entry.key is String && entry.value is String)
              entry.key as String: entry.value as String,
      };

      final plannedTimes = <String, String>{};

      final candidates = <
          ({String key, DateTime at, String body})
      >[];

      for (final city in cities.values) {
        final forecast = await _forecastFor(city);

        if (!ref.mounted ||
            version != _generalRainVersion ||
            !state.weatherAlerts ||
            _weatherSuspended) {
          return;
        }

        for (final day in forecast) {
          final rain = day.firstRainAtUtc;
          final now = DateTime.now().toUtc();

          if (!day.hasRain ||
              rain == null ||
              !rain.isAfter(now)) {
            continue;
          }

          final date =
              day.date.toIso8601String().substring(0, 10);

          final key = '${city.toLowerCase()}|$date';

          final previousTime = DateTime.tryParse(
            previousTimes[key] ?? '',
          );

          if (previousTime != null &&
              !previousTime.isAfter(now)) {
            plannedTimes[key] =
                previousTime.toIso8601String();
            continue;
          }

          var at = rain.subtract(
            const Duration(hours: 1),
          );

          if (!at.isAfter(now)) {
            at = previousTime ??
                now.add(const Duration(seconds: 10));
          }

          candidates.add((
            key: key,
            at: at,
            body: 'Rain expected in $city on '
                '${day.date.day}/${day.date.month}. '
                'Remember to bring your laundry inside '
                'and close the windows!',
          ));
        }
      }

      if (!ref.mounted ||
          version != _generalRainVersion ||
          !state.weatherAlerts ||
          _weatherSuspended) {
        return;
      }

      candidates.sort((a, b) => a.at.compareTo(b.at));

      final alerts = <
          int,
          ({DateTime at, String body})
      >{};

      var id = 200;

      for (final candidate in candidates.take(20)) {
        alerts[id++] = (
          at: candidate.at,
          body: candidate.body,
        );

        plannedTimes[candidate.key] =
            candidate.at.toIso8601String();
      }

      await reminders.updateGeneralRainAlerts(alerts);

      if (!ref.mounted ||
          version != _generalRainVersion ||
          !state.weatherAlerts ||
          _weatherSuspended) {
        return;
      }

      storage.write(
        'generalRainAlertTimes',
        plannedTimes,
      );
    } catch (error) {
      debugPrint('General rain alert error: $error');
    }
  }

  Future<List<DayForecast>> _forecastFor(String city) {
    final key = city.trim().toLowerCase();
    final now = DateTime.now();
    final cached = _forecastCache[key];

    if (cached != null &&
        now.difference(cached.fetchedAt) <
            const Duration(minutes: 15)) {
      return cached.forecast;
    }

    final forecast = _weatherService.fetchForecast(city);

    _forecastCache[key] = (
      fetchedAt: now,
      forecast: forecast,
    );

    return forecast;
  }

  bool _isWeatherSensitive(CleaningShift shift) {
    final description = '${shift.room} ${shift.task}';

    return RegExp(
      r'\b(balcony|terrace|garden|patio|outdoor|outdoors|laundry|clothesline|balcone|terrazzo|giardino|bucato|stendere)\b',
      caseSensitive: false,
    ).hasMatch(description);
  }

  Future<void> _checkWeatherReminders(int version) async {
    try {
      final groups = ref.read(homeGroupsProvider).groups;
      final schedules = ref.read(weeklyScheduleProvider);
      final storage = ref.read(storageProvider);

      final saved = storage.read('weatherAlertKeys');

      final notified = <String>{
        if (saved is List) ...saved.whereType<String>(),
      };

      final newKeys = <String>{};
      final warnings = <String>[];

      const weekdays = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];

      for (final group in groups) {
        if (!ref.mounted ||
            version != _weatherCheckVersion ||
            !state.weatherAlerts ||
            _weatherSuspended) {
          return;
        }

        final city = group.location.trim();
        final schedule = schedules[group];

        if (city.isEmpty || schedule == null) continue;

        final hasOutdoorTasks = schedule.values
            .expand((shifts) => shifts)
            .any((shift) =>
                !shift.isCompleted &&
                _isAssignedToCurrentUser(shift) &&
                _isWeatherSensitive(shift));

        if (!hasOutdoorTasks) continue;

        List<DayForecast> forecast;

        try {
          forecast = await _forecastFor(city);
        } catch (error) {
          debugPrint('Weather reminder unavailable: $error');
          continue;
        }

        if (!ref.mounted ||
            version != _weatherCheckVersion ||
            !state.weatherAlerts ||
            _weatherSuspended) {
          return;
        }

        for (final day in forecast) {
          if (!day.hasRain) continue;

          final weekday = weekdays[day.date.weekday - 1];
          final shifts = schedule[weekday] ?? const <CleaningShift>[];

          for (final shift in shifts) {
            if (shift.isCompleted ||
                !_isAssignedToCurrentUser(shift) ||
                !_isWeatherSensitive(shift)) {
              continue;
            }

            final date =
                day.date.toIso8601String().substring(0, 10);

            final key =
                '$date|${group.id}|${shift.room}|${shift.task}';

            if (notified.contains(key) ||
                !newKeys.add(key)) {
              continue;
            }

            warnings.add(
              '$weekday ${day.date.day}/${day.date.month}: '
              '${shift.task} ($city)',
            );
          }
        }
      }

      if (!ref.mounted ||
          version != _weatherCheckVersion ||
          !state.weatherAlerts ||
          _weatherSuspended ||
          warnings.isEmpty) {
        return;
      }

      await ref.read(reminderServiceProvider).showNow(
        id: ReminderService.weatherId,
        title: 'HouseDuties - Rain forecast',
        body: 'Rain expected. Consider rescheduling: '
            '${warnings.join('; ')}.',
      );

      if (!ref.mounted) return;

      final keys = [...notified, ...newKeys];

      storage.write(
        'weatherAlertKeys',
        keys.reversed.take(100).toList().reversed.toList(),
      );

      debugPrint('HouseDuties weather warning: $warnings');
    } catch (error) {
      debugPrint('Weather reminder error: $error');
    }
  }

  @override
  ReminderSettings build() {
    final storage = ref.watch(storageProvider);

    listenSelf(
      (previous, next) => storage.write('reminderSettings', next.toJson()),
    );

    final saved = storage.read('reminderSettings');
    if (saved is Map<String, dynamic>) {
      return ReminderSettings.fromJson(saved);
    }

    return const ReminderSettings();
  }

  Future<bool> setReminder(
    bool on, {
    required String title,
    required String body,
    required String confirmation,
  }) async {
    final reminders = ref.read(reminderServiceProvider);

    if (on) {
      if (!await reminders.requestPermission()) {
        return false;
      }

      await reminders.scheduleDaily(
        title: title,
        body: body,
      );

      await reminders.showNow(
        title: title,
        body: confirmation,
      );
    } else {
      await reminders.cancel();
    }

    state = state.copyWith(reminder: on);
    await refreshWeeklyCleaningReminders();
    return true;
  }

  Future<void> refreshWeeklyCleaningReminders() async {
    final weatherVersion = ++_weatherCheckVersion;

    if (state.weatherAlerts && !_weatherSuspended) {
      unawaited(_checkWeatherReminders(weatherVersion));
    }
    final reminders = ref.read(reminderServiceProvider);

    if (!state.reminder) {
      await reminders.updateWeeklyReminders({});
      return;
    }

    final groups = ref.read(homeGroupsProvider).groups;
    final schedules = ref.read(weeklyScheduleProvider);

    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    final messages = <int, String>{};

    for (var index = 0; index < weekdays.length; index++) {
      final tasks = <String>[];

      for (final group in groups) {
        final shifts =
            schedules[group]?[weekdays[index]] ?? const <CleaningShift>[];

        for (final shift in shifts) {
          if (shift.isCompleted || !_isAssignedToCurrentUser(shift)) {
            continue;
          }

          tasks.add(
            '${shift.task} (${shift.room}, ${group.name})',
          );
        }
      }

      if (tasks.isNotEmpty) {
        messages[index + 1] =
            'Your cleaning tasks: ${tasks.join(', ')}';
      }
    }

    await reminders.updateWeeklyReminders(messages);
  }
}

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
  ReminderSettingsNotifier.new,
);
