import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// LAB 5 - Local notifications
class ReminderService {
  static const _dailyId = 1;
  static const _confirmId = 2;
  static const weatherId = 108;

  static const _rainFirstId = 200;
  static const _rainLastId = 219;

  static Future<void> _rainQueue = Future<void>.value();

  Future<void> _enqueueRain(
    Future<void> Function() work,
  ) {
    final next = _rainQueue.then((_) => work());

    _rainQueue = next.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );

    return next;
  }
  static const hour = 8;

  final _plugin = FlutterLocalNotificationsPlugin();

  Future<void>? _ready;

  Future<void> _start() => _ready ??= _setUp();

  Future<void> _setUp() async {
    tz_data.initializeTimeZones();

    final zone = await FlutterTimezone.getLocalTimezone();
    final zoneId = zone.identifier;

    // Handle equivalent UTC/GMT identifiers.
    if (zoneId == 'GMT' ||
        zoneId == 'UTC' ||
        zoneId == 'Etc/UTC' ||
        zoneId == 'Etc/GMT') {
      tz.setLocalLocation(tz.UTC);
    } else {
      tz.setLocalLocation(tz.getLocation(zoneId));
    }

    debugPrint(
      'HouseDuties timezone: $zoneId -> ${tz.local.name}',
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(
          '@mipmap/ic_launcher',
        ),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<bool> requestPermission() async {
    await _start();

    final android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    final ios = _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();

    final granted =
        await android?.requestNotificationsPermission() ??
        await ios?.requestPermissions(
          alert: true,
          sound: true,
        );

    return granted ?? false;
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_reminder',
      'Daily reminder',
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> scheduleDaily({
    required String title,
    required String body,
  }) async {
    await _start();

    final now = tz.TZDateTime.now(tz.local);

    var next = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
    );

    if (!next.isAfter(now)) {
      next = next.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: _dailyId,
      scheduledDate: next,
      notificationDetails: _details,
      androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> showNow({
    int id = _confirmId,
    required String title,
    required String body,
  }) async {
    await _start();

    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _details,
    );
  }

  // Independent, non-recurring rain notifications.
  Future<void> updateGeneralRainAlerts(
    Map<int, ({DateTime at, String body})> alerts,
  ) {
    return _enqueueRain(() async {
      await _start();

      final pending = await _plugin.pendingNotificationRequests();

      for (final request in pending) {
        if (request.id >= _rainFirstId &&
            request.id <= _rainLastId) {
          await _plugin.cancel(id: request.id);
        }
      }

      final scheduledIds = <int>[];

      for (final entry in alerts.entries) {
        if (entry.key < _rainFirstId ||
            entry.key > _rainLastId) {
          continue;
        }

        final date = tz.TZDateTime.from(
          entry.value.at,
          tz.local,
        );

        if (!date.isAfter(tz.TZDateTime.now(tz.local))) {
          continue;
        }

        await _plugin.zonedSchedule(
          id: entry.key,
          title: 'HouseDuties - Rain alert',
          body: entry.value.body,
          scheduledDate: date,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'weather_alerts',
              'Weather alerts',
            ),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode:
              AndroidScheduleMode.inexactAllowWhileIdle,
        );

        scheduledIds.add(entry.key);
      }

      debugPrint(
        'HouseDuties general rain alerts scheduled: $scheduledIds',
      );
    });
  }

  Future<void> cancelGeneralRainAlerts() {
    return _enqueueRain(() async {
      await _start();

      await _plugin.cancel(id: weatherId);

      for (var id = _rainFirstId; id <= _rainLastId; id++) {
        await _plugin.cancel(id: id);
      }

      debugPrint('HouseDuties general rain alerts cancelled');
    });
  }

  Future<void> cancel() async {
    await _start();
    await _plugin.cancel(id: _dailyId);

  }

  // Weekly cleaning reminders - one notification per weekday.
  // IDs 101-107 do not interfere with the daily reminder (ID 1).
  Future<void> updateWeeklyReminders(
    Map<int, String> messages,
  ) async {
    await _start();

    final now = tz.TZDateTime.now(tz.local);

    for (var weekday = 1; weekday <= 7; weekday++) {
      final notificationId = 100 + weekday;

      // Remove the previous reminder for this weekday.
      await _plugin.cancel(id: notificationId);

      final message = messages[weekday];

      if (message == null || message.trim().isEmpty) {
        continue;
      }

      // Find the next occurrence of this weekday at 8:00.
      var next = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
      );

      while (next.weekday != weekday ||
          !next.isAfter(now)) {
        next = tz.TZDateTime(
          tz.local,
          next.year,
          next.month,
          next.day + 1,
          hour,
        );
      }

      await _plugin.zonedSchedule(
        id: notificationId,
        title: 'HouseDuties - Cleaning reminder',
        body: message,
        scheduledDate: next,
        notificationDetails: _details,
        androidScheduleMode:
            AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents:
            DateTimeComponents.dayOfWeekAndTime,
      );
    }

    final pending = await _plugin.pendingNotificationRequests();

    final weeklyIds = pending
        .where((request) => request.id >= 101 && request.id <= 107)
        .map((request) => request.id)
        .toList()
      ..sort();

    debugPrint(
      'HouseDuties weekly reminders scheduled: $weeklyIds',
    );
  }

}