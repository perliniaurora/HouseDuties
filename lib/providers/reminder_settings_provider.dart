import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cleaning_shift.dart';
import '../models/reminder_settings.dart';
import '../services/notifications.dart';
import '../services/weather_api.dart';
import '../services/weather_forecast_cache.dart';
import 'account_profile_provider.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';
import 'session_providers.dart';
import 'weekly_schedule_provider.dart';

part 'reminder_weather_logic.dart';

class ReminderSettingsNotifier extends Notifier<ReminderSettings>
    with _ReminderWeatherLogic {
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

      await reminders.scheduleDaily(title: title, body: body);

      await reminders.showNow(title: title, body: confirmation);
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
            shift.task.isEmpty
                ? '${shift.room} (${group.name})'
                : '${shift.room} - ${shift.task} (${group.name})',
          );
        }
      }

      if (tasks.isNotEmpty) {
        messages[index + 1] = 'Your cleaning shifts: ${tasks.join(', ')}';
      }
    }

    await reminders.updateWeeklyReminders(messages);
  }
}

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
      ReminderSettingsNotifier.new,
    );
