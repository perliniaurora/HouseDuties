part of 'reminder_settings_provider.dart';

mixin _ReminderWeatherLogic on Notifier<ReminderSettings> {
  final _weatherCache = WeatherForecastCache();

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
        final forecast = await _weatherCache.forecastFor(city);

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
          forecast = await _weatherCache.forecastFor(city);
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
}
