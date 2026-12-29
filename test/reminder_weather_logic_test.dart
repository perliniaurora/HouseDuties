import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:house_duties/models/calendar_schedule.dart';
import 'package:house_duties/models/day_forecast.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/models/reminder_settings.dart';
import 'package:house_duties/models/cleaning_shift.dart';

import 'package:house_duties/providers/calendar_schedule_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/reminder_settings_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/providers/account_profile_provider.dart';

import 'package:house_duties/services/notifications.dart';
import 'package:house_duties/services/storage.dart';
import 'package:house_duties/services/weather_forecast_cache.dart';

import 'package:house_duties/utils/schedule_dates.dart';

class FakeReminderService extends ReminderService {
  bool permissionGranted;

  int cancelGeneralCalls = 0;
  int updateGeneralCalls = 0;
  int showNowCalls = 0;

  int? lastShownId;
  String? lastShownTitle;
  String? lastShownBody;

  Map<int, ({DateTime at, String body})> lastGeneralAlerts = {};

  FakeReminderService({this.permissionGranted = true});

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> cancelGeneralRainAlerts() async {
    cancelGeneralCalls++;
  }

  @override
  Future<void> updateGeneralRainAlerts(
    Map<int, ({DateTime at, String body})> alerts,
  ) async {
    updateGeneralCalls++;
    lastGeneralAlerts = Map.of(alerts);
  }

  @override
  Future<void> showNow({
    int id = ReminderService.weatherId,
    required String title,
    required String body,
  }) async {
    showNowCalls++;
    lastShownId = id;
    lastShownTitle = title;
    lastShownBody = body;
  }
}

class FakeWeatherForecastCache extends WeatherForecastCache {
  final Map<String, List<DayForecast>> forecasts;
  final List<String> requestedCities = [];
  final Object? error;

  FakeWeatherForecastCache(this.forecasts, {this.error});

  @override
  Future<List<DayForecast>> forecastFor(String city) async {
    requestedCities.add(city);

    if (error != null) {
      throw error!;
    }

    return forecasts[city.trim().toLowerCase()] ?? [];
  }
}

class InvalidGeneralRainTimesStorage extends AppStorage {
  InvalidGeneralRainTimesStorage(File file, Map<String, dynamic> data)
    : super(file, data);

  @override
  dynamic read(String key) {
    if (key == 'generalRainAlertTimes') {
      return {
        123: 'invalid-key',
        'invalid-value': 123,
        'rome|invalid-date': 'not-a-valid-date',
      };
    }

    return super.read(key);
  }
}

class ThrowingReadAppStorage extends AppStorage {
  ThrowingReadAppStorage(File file, Map<String, dynamic> data)
    : super(file, data);

  @override
  dynamic read(String key) {
    if (key == 'weatherAlertKeys') {
      throw StateError('Simulated storage read error');
    }

    return super.read(key);
  }
}

class FakeHomeGroupsNotifier extends HomeGroupsNotifier {
  final HomeGroupsState initialState;

  FakeHomeGroupsNotifier(this.initialState);

  @override
  HomeGroupsState build() => initialState;
}

class FakeCalendarScheduleNotifier extends CalendarScheduleNotifier {
  final CalendarSchedulesState initialState;

  FakeCalendarScheduleNotifier(this.initialState);

  @override
  CalendarSchedulesState build() => initialState;
}

void main() {
  late Directory tempDirectory;
  late AppStorage storage;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp(
      'house_duties_weather_test_',
    );

    storage = AppStorage(File('${tempDirectory.path}/storage.json'), {});
  });

  tearDown(() async {
    await storage.write('_testFlush', true);
    await tempDirectory.delete(recursive: true);
  });

  ProviderContainer createContainer({
    required FakeReminderService reminders,
    required FakeWeatherForecastCache weatherCache,
    HomeGroupsState? groups,
    CalendarSchedulesState schedules = const {},
    Map<String, dynamic>? savedSettings,
  }) {
    if (savedSettings != null) {
      storage = AppStorage(File('${tempDirectory.path}/storage.json'), {
        'reminderSettings': savedSettings,
      });
    }

    return ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(storage),
        reminderServiceProvider.overrideWith((ref) => reminders),
        weatherForecastCacheProvider.overrideWith((ref) => weatherCache),
        currentUserIdProvider.overrideWithValue('user-1'),
        homeGroupsProvider.overrideWith(
          () => FakeHomeGroupsNotifier(
            groups ?? const HomeGroupsState(groups: [], activeGroup: null),
          ),
        ),
        calendarScheduleProvider.overrideWith(
          () => FakeCalendarScheduleNotifier(schedules),
        ),
      ],
    );
  }

  test('does not enable weather alerts when permission is denied', () async {
    final reminders = FakeReminderService(permissionGranted: false);
    final weatherCache = FakeWeatherForecastCache({});

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final notifier = container.read(reminderSettingsProvider.notifier);
    final result = await notifier.setWeatherAlerts(true);

    expect(result, isFalse);
    expect(container.read(reminderSettingsProvider).weatherAlerts, isFalse);
    expect(reminders.cancelGeneralCalls, 0);
  });

  test('enables weather alerts when permission is granted', () async {
    final reminders = FakeReminderService();
    final weatherCache = FakeWeatherForecastCache({});

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final notifier = container.read(reminderSettingsProvider.notifier);
    final result = await notifier.setWeatherAlerts(true);

    expect(result, isTrue);
    expect(container.read(reminderSettingsProvider).weatherAlerts, isTrue);
  });

  test('disabling weather alerts cancels general rain notifications', () async {
    final reminders = FakeReminderService();
    final weatherCache = FakeWeatherForecastCache({});

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      savedSettings: const ReminderSettings(weatherAlerts: true).toJson(),
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final notifier = container.read(reminderSettingsProvider.notifier);
    final result = await notifier.setWeatherAlerts(false);

    expect(result, isTrue);
    expect(container.read(reminderSettingsProvider).weatherAlerts, isFalse);
    expect(reminders.cancelGeneralCalls, 1);
  });

  test('general rain alerts fetch each city only once', () async {
    final reminders = FakeReminderService();

    final rainTime = DateTime.now().toUtc().add(const Duration(hours: 4));

    final weatherCache = FakeWeatherForecastCache({
      'rome': [
        DayForecast(
          date: DateTime.now().add(const Duration(days: 1)),
          minTemp: 10,
          maxTemp: 18,
          condition: 'Rain',
          hasRain: true,
          firstRainAtUtc: rainTime,
        ),
      ],
    });

    final groups = HomeGroupsState(
      groups: const [
        HomeGroup(id: 'group-1', name: 'House 1', location: 'Rome'),
        HomeGroup(id: 'group-2', name: 'House 2', location: '  ROME  '),
        HomeGroup(id: 'group-3', name: 'House 3', location: ''),
        HomeGroup(id: '', name: 'Invalid group', location: 'Milan'),
      ],
      activeGroup: null,
    );

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      groups: groups,
      savedSettings: const ReminderSettings(weatherAlerts: true).toJson(),
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final notifier = container.read(reminderSettingsProvider.notifier);

    await notifier.refreshGeneralRainAlerts();

    expect(weatherCache.requestedCities, ['ROME']);
    expect(reminders.updateGeneralCalls, 1);
    expect(reminders.lastGeneralAlerts, hasLength(1));

    final alert = reminders.lastGeneralAlerts.values.single;

    expect(alert.body.toLowerCase(), contains('rome'));
    expect(alert.at.isAfter(DateTime.now()), isTrue);
  });

  test(
    'does not schedule general alerts when weather alerts are disabled',
    () async {
      final reminders = FakeReminderService();
      final weatherCache = FakeWeatherForecastCache({'rome': []});

      final groups = HomeGroupsState(
        groups: const [
          HomeGroup(id: 'group-1', name: 'House', location: 'Rome'),
        ],
        activeGroup: null,
      );

      final container = createContainer(
        reminders: reminders,
        weatherCache: weatherCache,
        groups: groups,
      );

      addTearDown(container.dispose);

      container.listen(reminderSettingsProvider, (previous, next) {});

      final notifier = container.read(reminderSettingsProvider.notifier);

      await notifier.refreshGeneralRainAlerts();

      expect(weatherCache.requestedCities, isEmpty);
      expect(reminders.updateGeneralCalls, 0);
    },
  );

  test('suspends weather alerts and resumes them for the session', () async {
    final reminders = FakeReminderService();
    final weatherCache = FakeWeatherForecastCache({'rome': []});

    final groups = HomeGroupsState(
      groups: const [HomeGroup(id: 'group-1', name: 'House', location: 'Rome')],
      activeGroup: null,
    );

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      groups: groups,
      savedSettings: const ReminderSettings(weatherAlerts: true).toJson(),
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final notifier = container.read(reminderSettingsProvider.notifier);

    await notifier.stopWeatherAlertsForSession();

    expect(reminders.cancelGeneralCalls, 1);

    notifier.refreshWeatherAlerts();

    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(weatherCache.requestedCities, isEmpty);

    notifier.resumeWeatherAlertsForSession();

    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(weatherCache.requestedCities, contains('Rome'));
  });

  test('shows a warning for rain on an outdoor task assigned by UID', () async {
    final reminders = FakeReminderService();

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);

    final weatherCache = FakeWeatherForecastCache({
      'rome': [
        DayForecast(
          date: date,
          minTemp: 10,
          maxTemp: 18,
          condition: 'Rain',
          hasRain: true,
          firstRainAtUtc: DateTime.now().toUtc().add(const Duration(hours: 3)),
        ),
      ],
    });

    final groups = HomeGroupsState(
      groups: const [HomeGroup(id: 'group-1', name: 'House', location: 'Rome')],
      activeGroup: null,
    );

    final schedules = <String, AsyncValue<DatedShiftsMap>>{
      'group-1': AsyncData({
        ScheduleDates.key(date): [
          const CleaningShift(
            room: 'Balcony',
            task: 'Clean balcony',
            assignedTo: 'Alex',
            assignedToUid: 'user-1',
          ),
        ],
      }),
    };

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      groups: groups,
      schedules: schedules,
      savedSettings: const ReminderSettings(weatherAlerts: true).toJson(),
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final notifier = container.read(reminderSettingsProvider.notifier);

    notifier.refreshWeatherAlerts();

    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(reminders.showNowCalls, 1);
    expect(reminders.lastShownId, ReminderService.weatherId);
    expect(reminders.lastShownTitle, 'HouseDuties - Rain forecast');
    expect(reminders.lastShownBody, contains('Clean balcony'));
    expect(reminders.lastShownBody, contains('Rome'));

    final savedKeys = storage.read('weatherAlertKeys') as List;

    expect(savedKeys, hasLength(1));
    expect(savedKeys.single, contains('group-1'));
  });

  test('does not repeat an already saved weather warning', () async {
    final reminders = FakeReminderService();

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    final dateKey = ScheduleDates.key(date);

    const shift = CleaningShift(
      room: 'Garden',
      task: 'Water plants',
      assignedTo: 'Alex',
      assignedToUid: 'user-1',
    );

    final warningKey = '$dateKey|group-1|Garden|Water plants';

    storage = AppStorage(File('${tempDirectory.path}/storage.json'), {
      'reminderSettings': const ReminderSettings(weatherAlerts: true).toJson(),
      'weatherAlertKeys': [warningKey],
    });

    final weatherCache = FakeWeatherForecastCache({
      'rome': [
        DayForecast(
          date: date,
          minTemp: 10,
          maxTemp: 18,
          condition: 'Rain',
          hasRain: true,
        ),
      ],
    });

    final groups = HomeGroupsState(
      groups: const [HomeGroup(id: 'group-1', name: 'House', location: 'Rome')],
      activeGroup: null,
    );

    final schedules = <String, AsyncValue<DatedShiftsMap>>{
      'group-1': AsyncData({
        dateKey: [shift],
      }),
    };

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      groups: groups,
      schedules: schedules,
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    container.read(reminderSettingsProvider.notifier).refreshWeatherAlerts();

    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(reminders.showNowCalls, 0);
  });

  test('matches outdoor shifts using the account profile name', () async {
    final reminders = FakeReminderService();

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);

    final weatherCache = FakeWeatherForecastCache({
      'rome': [
        DayForecast(
          date: date,
          minTemp: 10,
          maxTemp: 18,
          condition: 'Rain',
          hasRain: true,
        ),
      ],
    });

    final groups = HomeGroupsState(
      groups: const [HomeGroup(id: 'group-1', name: 'House', location: 'Rome')],
      activeGroup: null,
    );

    final schedules = <String, AsyncValue<DatedShiftsMap>>{
      'group-1': AsyncData({
        ScheduleDates.key(date): [
          const CleaningShift(
            room: 'Terrace',
            task: 'Clean terrace',
            assignedTo: 'Alex',
          ),
        ],
      }),
    };

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      groups: groups,
      schedules: schedules,
      savedSettings: const ReminderSettings(weatherAlerts: true).toJson(),
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    container
        .read(accountProfileProvider.notifier)
        .updateProfile(' Alex ', 'alex@example.com');

    container.read(reminderSettingsProvider.notifier).refreshWeatherAlerts();

    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(reminders.showNowCalls, 1);
    expect(reminders.lastShownBody, contains('Clean terrace'));
  });

  test('ignores completed and indoor shifts when checking weather', () async {
    final reminders = FakeReminderService();

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);

    final weatherCache = FakeWeatherForecastCache({
      'rome': [
        DayForecast(
          date: date,
          minTemp: 10,
          maxTemp: 18,
          condition: 'Rain',
          hasRain: true,
        ),
      ],
    });

    final groups = HomeGroupsState(
      groups: const [HomeGroup(id: 'group-1', name: 'House', location: 'Rome')],
      activeGroup: null,
    );

    final schedules = <String, AsyncValue<DatedShiftsMap>>{
      'group-1': AsyncData({
        ScheduleDates.key(date): [
          const CleaningShift(
            room: 'Garden',
            task: 'Water plants',
            assignedTo: 'Alex',
            assignedToUid: 'user-1',
            isCompleted: true,
          ),
          const CleaningShift(
            room: 'Kitchen',
            task: 'Clean kitchen',
            assignedTo: 'Alex',
            assignedToUid: 'user-1',
          ),
          const CleaningShift(
            room: 'Balcony',
            task: 'Clean balcony',
            assignedTo: 'Other',
            assignedToUid: 'user-2',
          ),
        ],
      }),
    };

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      groups: groups,
      schedules: schedules,
      savedSettings: const ReminderSettings(weatherAlerts: true).toJson(),
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    container.read(reminderSettingsProvider.notifier).refreshWeatherAlerts();

    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(reminders.showNowCalls, 0);
  });

  test('handles errors while fetching general rain forecasts', () async {
    final reminders = FakeReminderService();

    final weatherCache = FakeWeatherForecastCache(
      {},
      error: Exception('Forecast unavailable'),
    );

    final groups = HomeGroupsState(
      groups: const [HomeGroup(id: 'group-1', name: 'House', location: 'Rome')],
      activeGroup: null,
    );

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      groups: groups,
      savedSettings: const ReminderSettings(weatherAlerts: true).toJson(),
    );

    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final notifier = container.read(reminderSettingsProvider.notifier);

    await expectLater(notifier.refreshGeneralRainAlerts(), completes);

    expect(reminders.updateGeneralCalls, 0);
  });

  // TEST AGGIUNTIVI

  test('handles invalid entries in saved general rain alert times', () async {
    final reminders = FakeReminderService();

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);

    storage = InvalidGeneralRainTimesStorage(
      File('${tempDirectory.path}/storage.json'),
      {
        'reminderSettings': const ReminderSettings(weatherAlerts: true)
            .toJson(),
      },
    );

    final rainTime = DateTime.now().toUtc().add(const Duration(hours: 4));

    final weatherCache = FakeWeatherForecastCache({
      'rome': [
        DayForecast(
          date: date,
          minTemp: 10,
          maxTemp: 18,
          condition: 'Rain',
          hasRain: true,
          firstRainAtUtc: rainTime,
        ),
      ],
    });

    final groups = HomeGroupsState(
      groups: const [HomeGroup(id: 'group-1', name: 'House', location: 'Rome')],
      activeGroup: null,
    );

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      groups: groups,
    );

    addTearDown(container.dispose);
    container.listen(reminderSettingsProvider, (previous, next) {});

    await container
        .read(reminderSettingsProvider.notifier)
        .refreshGeneralRainAlerts();

    expect(reminders.updateGeneralCalls, 1);
    expect(reminders.lastGeneralAlerts, hasLength(1));
  });

  test(
    'keeps a previously saved general rain alert time in the past',
    () async {
      final reminders = FakeReminderService();

      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
      final dateKey = date.toIso8601String().substring(0, 10);

      final previousTime = DateTime.now().toUtc().subtract(
        const Duration(hours: 1),
      );

      final rainTime = DateTime.now().toUtc().add(const Duration(hours: 4));

      storage = AppStorage(File('${tempDirectory.path}/storage.json'), {
        'reminderSettings': const ReminderSettings(weatherAlerts: true)
            .toJson(),
        'generalRainAlertTimes': {
          'rome|$dateKey': previousTime.toIso8601String(),
        },
      });

      final weatherCache = FakeWeatherForecastCache({
        'rome': [
          DayForecast(
            date: date,
            minTemp: 10,
            maxTemp: 18,
            condition: 'Rain',
            hasRain: true,
            firstRainAtUtc: rainTime,
          ),
        ],
      });

      final groups = HomeGroupsState(
        groups: const [
          HomeGroup(id: 'group-1', name: 'House', location: 'Rome'),
        ],
        activeGroup: null,
      );

      final container = createContainer(
        reminders: reminders,
        weatherCache: weatherCache,
        groups: groups,
      );

      addTearDown(container.dispose);
      container.listen(reminderSettingsProvider, (previous, next) {});

      await container
          .read(reminderSettingsProvider.notifier)
          .refreshGeneralRainAlerts();

      expect(reminders.lastGeneralAlerts, isEmpty);

      final saved = storage.read('generalRainAlertTimes') as Map;
      expect(saved['rome|$dateKey'], previousTime.toIso8601String());
    },
  );

  test(
    'uses a fallback time when the rain alert time is already past',
    () async {
      final reminders = FakeReminderService();

      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);

      final rainTime = DateTime.now().toUtc().add(const Duration(minutes: 30));

      final weatherCache = FakeWeatherForecastCache({
        'rome': [
          DayForecast(
            date: date,
            minTemp: 10,
            maxTemp: 18,
            condition: 'Rain',
            hasRain: true,
            firstRainAtUtc: rainTime,
          ),
        ],
      });

      final groups = HomeGroupsState(
        groups: const [
          HomeGroup(id: 'group-1', name: 'House', location: 'Rome'),
        ],
        activeGroup: null,
      );

      final container = createContainer(
        reminders: reminders,
        weatherCache: weatherCache,
        groups: groups,
        savedSettings: const ReminderSettings(weatherAlerts: true).toJson(),
      );

      addTearDown(container.dispose);
      container.listen(reminderSettingsProvider, (previous, next) {});

      await container
          .read(reminderSettingsProvider.notifier)
          .refreshGeneralRainAlerts();

      expect(reminders.lastGeneralAlerts, hasLength(1));

      final alert = reminders.lastGeneralAlerts.values.single;
      final now = DateTime.now().toUtc();

      expect(alert.at.isAfter(now), isTrue);
      expect(alert.at.difference(now), lessThan(const Duration(minutes: 1)));
    },
  );

  test('continues when personal weather forecast fetching fails', () async {
    final reminders = FakeReminderService();

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);

    final weatherCache = FakeWeatherForecastCache(
      {},
      error: Exception('Personal forecast unavailable'),
    );

    final groups = HomeGroupsState(
      groups: const [HomeGroup(id: 'group-1', name: 'House', location: 'Rome')],
      activeGroup: null,
    );

    final schedules = <String, AsyncValue<DatedShiftsMap>>{
      'group-1': AsyncData({
        ScheduleDates.key(date): [
          const CleaningShift(
            room: 'Balcony',
            task: 'Clean balcony',
            assignedTo: 'Alex',
            assignedToUid: 'user-1',
          ),
        ],
      }),
    };

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
      groups: groups,
      schedules: schedules,
      savedSettings: const ReminderSettings(weatherAlerts: true).toJson(),
    );

    addTearDown(container.dispose);
    container.listen(reminderSettingsProvider, (previous, next) {});

    container.read(reminderSettingsProvider.notifier).refreshWeatherAlerts();

    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(reminders.showNowCalls, 0);
    expect(weatherCache.requestedCities, contains('Rome'));
  });

  test('handles unexpected errors while checking weather reminders', () async {
    final reminders = FakeReminderService();
    final weatherCache = FakeWeatherForecastCache({});

    storage = ThrowingReadAppStorage(
      File('${tempDirectory.path}/storage.json'),
      {
        'reminderSettings': const ReminderSettings(weatherAlerts: true)
            .toJson(),
      },
    );

    final container = createContainer(
      reminders: reminders,
      weatherCache: weatherCache,
    );

    addTearDown(container.dispose);
    container.listen(reminderSettingsProvider, (previous, next) {});

    container.read(reminderSettingsProvider.notifier).refreshWeatherAlerts();

    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(reminders.showNowCalls, 0);
  });
}
