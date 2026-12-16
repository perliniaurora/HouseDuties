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
import 'calendar_schedule_provider.dart';
import '../utils/schedule_dates.dart';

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
    await refreshCleaningReminders();
    return true;
  }

  Future<void> refreshCleaningReminders() async {
    final weatherVersion = ++_weatherCheckVersion;

    if (state.weatherAlerts && !_weatherSuspended) {
      unawaited(_checkWeatherReminders(weatherVersion));
    }

    final reminders = ref.read(reminderServiceProvider);

    if (!state.reminder) {
      await reminders.updateCleaningReminders({});
      return;
    }

    final groups = ref.read(homeGroupsProvider).groups;
    final schedules = ref.read(calendarScheduleProvider);

    final today = ScheduleDates.key(DateTime.now());
    final tasksByDate = <String, List<String>>{};

    for (final group in groups) {
      final schedule = schedules[group.id]?.asData?.value;

      if (schedule == null) continue;

      for (final entry in schedule.entries) {
        if (entry.key.compareTo(today) < 0) continue;

        for (final shift in entry.value) {
          if (shift.isCompleted || !_isAssignedToCurrentUser(shift)) {
            continue;
          }

          final tasks = tasksByDate.putIfAbsent(entry.key, () => []);

          tasks.add(
            shift.task.isEmpty
                ? '${shift.room} (${group.name})'
                : '${shift.room} - ${shift.task} (${group.name})',
          );
        }
      }
    }

    final messages = <String, String>{
      for (final entry in tasksByDate.entries)
        entry.key: 'Your cleaning shifts: ${entry.value.join(', ')}',
    };

    await reminders.updateCleaningReminders(messages);
  }
}

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
      ReminderSettingsNotifier.new,
    );
