import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/services/notifications.dart';

import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show FlutterLocalNotificationsPlatform;
import 'package:flutter_local_notifications/src/platform_flutter_local_notifications.dart'
    show AndroidFlutterLocalNotificationsPlugin;

const notificationChannel = MethodChannel(
  'dexterous.com/flutter/local_notifications',
);

const timezoneChannel = MethodChannel('flutter_timezone');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls.clear();

    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(timezoneChannel, (call) async {
          return 'UTC';
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(notificationChannel, (call) async {
          calls.add(call);

          switch (call.method) {
            case 'initialize':
            case 'requestNotificationsPermission':
              return true;
            case 'pendingNotificationRequests':
              return <Map<String, dynamic>>[];
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(notificationChannel, null);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(timezoneChannel, null);

    debugDefaultTargetPlatformOverride = null;
  });

  group('ReminderService', () {
    test(
      'initializes the plugin and requests notification permission',
      () async {
        final service = ReminderService();

        final granted = await service.requestPermission();

        expect(granted, isTrue);
        expect(
          calls.where((call) => call.method == 'initialize'),
          hasLength(1),
        );
        expect(
          calls.any((call) => call.method == 'requestNotificationsPermission'),
          isTrue,
        );
      },
    );

    test('shows an immediate notification with the default ID', () async {
      final service = ReminderService();

      await service.showNow(title: 'Test title', body: 'Test body');

      final call = calls.singleWhere((call) => call.method == 'show');
      final arguments = Map<String, dynamic>.from(call.arguments);

      expect(arguments['id'], 2);
      expect(arguments['title'], 'Test title');
      expect(arguments['body'], 'Test body');
    });

    test('shows an immediate notification with a custom ID', () async {
      final service = ReminderService();

      await service.showNow(id: 55, title: 'Custom', body: 'Custom body');

      final call = calls.singleWhere((call) => call.method == 'show');
      final arguments = Map<String, dynamic>.from(call.arguments);

      expect(arguments['id'], 55);
      expect(arguments['title'], 'Custom');
    });

    test('schedules a daily notification', () async {
      final service = ReminderService();

      await service.scheduleDaily(
        title: 'Daily reminder',
        body: 'Do your tasks',
      );

      final call = calls.singleWhere((call) => call.method == 'zonedSchedule');
      final arguments = Map<String, dynamic>.from(call.arguments);

      expect(arguments['id'], 1);
      expect(arguments['title'], 'Daily reminder');
      expect(arguments['body'], 'Do your tasks');
      expect(arguments['matchDateTimeComponents'], isNotNull);
    });

    test('cancels the daily notification', () async {
      final service = ReminderService();

      await service.cancel();

      final cancelCalls = calls.where((call) => call.method == 'cancel');

      expect(cancelCalls, hasLength(1));

      final arguments = Map<String, dynamic>.from(cancelCalls.first.arguments);

      expect(arguments['id'], 1);
      expect(arguments['tag'], isNull);
    });

    test(
      'schedules only valid future rain alerts within the allowed IDs',
      () async {
        final service = ReminderService();

        final future = DateTime.now().add(const Duration(days: 3));
        final past = DateTime.now().subtract(const Duration(days: 2));

        await service.updateGeneralRainAlerts({
          200: (at: future, body: 'Rain expected'),
          201: (at: past, body: 'Past rain'),
          199: (at: future, body: 'Invalid low ID'),
          220: (at: future, body: 'Invalid high ID'),
        });

        final scheduled = calls
            .where((call) => call.method == 'zonedSchedule')
            .toList();

        expect(scheduled, hasLength(1));

        final arguments = Map<String, dynamic>.from(scheduled.single.arguments);

        expect(arguments['id'], 200);
        expect(arguments['title'], 'HouseDuties - Rain alert');
        expect(arguments['body'], 'Rain expected');
      },
    );

    test('cancels all general rain alert IDs', () async {
      final service = ReminderService();

      await service.cancelGeneralRainAlerts();

      final cancelledIds = calls
          .where((call) => call.method == 'cancel')
          .map((call) => Map<String, dynamic>.from(call.arguments)['id'] as int)
          .toList();

      expect(cancelledIds, contains(108));
      expect(cancelledIds, contains(200));
      expect(cancelledIds, contains(219));
      expect(cancelledIds, hasLength(21));
    });

    test('schedules only valid future cleaning reminders', () async {
      final service = ReminderService();

      final future = DateTime.now().add(const Duration(days: 3));
      final past = DateTime.now().subtract(const Duration(days: 3));

      String key(DateTime date) {
        final year = date.year.toString().padLeft(4, '0');
        final month = date.month.toString().padLeft(2, '0');
        final day = date.day.toString().padLeft(2, '0');
        return '$year-$month-$day';
      }

      await service.updateCleaningReminders({
        key(future): '  Clean the kitchen  ',
        key(past): 'Past reminder',
        'invalid-date': 'Invalid date',
        key(future.add(const Duration(days: 1))): '   ',
      });

      final scheduled = calls
          .where((call) => call.method == 'zonedSchedule')
          .toList();

      expect(scheduled, hasLength(1));

      final arguments = Map<String, dynamic>.from(scheduled.single.arguments);

      expect(arguments['id'], 1000);
      expect(arguments['title'], 'HouseDuties - Cleaning reminder');
      expect(arguments['body'], 'Clean the kitchen');
    });

    test('does not schedule more than 40 cleaning reminders', () async {
      final service = ReminderService();

      final start = DateTime.now().add(const Duration(days: 3));

      String key(DateTime date) {
        final year = date.year.toString().padLeft(4, '0');
        final month = date.month.toString().padLeft(2, '0');
        final day = date.day.toString().padLeft(2, '0');
        return '$year-$month-$day';
      }

      final messages = <String, String>{};

      for (var i = 0; i < 45; i++) {
        messages[key(start.add(Duration(days: i)))] = 'Reminder $i';
      }

      await service.updateCleaningReminders(messages);

      final scheduled = calls.where((call) => call.method == 'zonedSchedule');

      expect(scheduled, hasLength(40));
    });
  });
}
