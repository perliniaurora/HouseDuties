import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:house_duties/models/account_profile.dart';
import 'package:house_duties/models/calendar_schedule.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/models/reminder_settings.dart';
import 'package:house_duties/providers/calendar_schedule_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/reminder_settings_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/services/notifications.dart';
import 'package:house_duties/services/storage.dart';
import 'package:house_duties/utils/schedule_dates.dart';

class FakeReminderService extends ReminderService {
  bool permissionGranted;
  int permissionCalls = 0;
  int scheduleCalls = 0;
  int showCalls = 0;
  int cancelCalls = 0;
  int updateCalls = 0;

  String? scheduledTitle;
  String? scheduledBody;
  String? shownTitle;
  String? shownBody;

  Map<String, String> lastCleaningReminders = {};

  FakeReminderService({this.permissionGranted = true});

  @override
  Future<bool> requestPermission() async {
    permissionCalls++;
    return permissionGranted;
  }

  @override
  Future<void> scheduleDaily({
    required String title,
    required String body,
  }) async {
    scheduleCalls++;
    scheduledTitle = title;
    scheduledBody = body;
  }

  @override
  Future<void> showNow({
    int id = 2,
    required String title,
    required String body,
  }) async {
    showCalls++;
    shownTitle = title;
    shownBody = body;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  @override
  Future<void> updateCleaningReminders(
    Map<String, String> messages,
  ) async {
    updateCalls++;
    lastCleaningReminders = Map.of(messages);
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
      'reminder_settings_test_',
    );
    storage = AppStorage(
      File('${tempDirectory.path}/storage.json'),
      {},
    );
  });

  tearDown(() async {
    await storage.write('_testFlush', true);
    await tempDirectory.delete(recursive: true);
  });

  ProviderContainer createContainer({
    required FakeReminderService reminders,
    HomeGroupsState? groups,
    CalendarSchedulesState schedules = const {},
    String currentUid = 'user-1',
    String profileName = '',
    Map<String, dynamic>? savedSettings,
  }) {
    final initialData = <String, dynamic>{
      if (savedSettings != null) 'reminderSettings': savedSettings,
      if (profileName.isNotEmpty)
        'accountProfile': AccountProfile(name: profileName).toJson(),
    };

    storage = AppStorage(
      File('${tempDirectory.path}/storage.json'),
      initialData,
    );

    return ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(storage),
        reminderServiceProvider.overrideWith((ref) => reminders),
        currentUserIdProvider.overrideWithValue(currentUid),
        homeGroupsProvider.overrideWith(
          () => FakeHomeGroupsNotifier(
            groups ??
                const HomeGroupsState(
                  groups: [],
                  activeGroup: null,
                ),
          ),
        ),
        calendarScheduleProvider.overrideWith(
          () => FakeCalendarScheduleNotifier(schedules),
        ),
      ],
    );
  }

  test('does not enable reminders when permission is denied', () async {
    final reminders = FakeReminderService(permissionGranted: false);
    final container = createContainer(reminders: reminders);
    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final result = await container
        .read(reminderSettingsProvider.notifier)
        .setReminder(
          true,
          title: 'Daily reminder',
          body: 'Remember your tasks',
          confirmation: 'Reminder enabled',
        );

    expect(result, isFalse);
    expect(container.read(reminderSettingsProvider).reminder, isFalse);
    expect(reminders.permissionCalls, 1);
    expect(reminders.scheduleCalls, 0);
    expect(reminders.showCalls, 0);
    expect(reminders.updateCalls, 0);
  });

  test('enables reminders and schedules the daily notification', () async {
    final reminders = FakeReminderService();
    final container = createContainer(reminders: reminders);
    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final result = await container
        .read(reminderSettingsProvider.notifier)
        .setReminder(
          true,
          title: 'Cleaning',
          body: 'Check your cleaning tasks',
          confirmation: 'Notifications enabled',
        );

    expect(result, isTrue);
    expect(container.read(reminderSettingsProvider).reminder, isTrue);
    expect(reminders.permissionCalls, 1);
    expect(reminders.scheduleCalls, 1);
    expect(reminders.scheduledTitle, 'Cleaning');
    expect(reminders.scheduledBody, 'Check your cleaning tasks');
    expect(reminders.showCalls, 1);
    expect(reminders.shownTitle, 'Cleaning');
    expect(reminders.shownBody, 'Notifications enabled');
    expect(reminders.updateCalls, 1);
    expect(reminders.lastCleaningReminders, isEmpty);
  });

  test('disabling reminders cancels notifications and clears schedules', () async {
    final reminders = FakeReminderService();
    final container = createContainer(
      reminders: reminders,
      savedSettings: const ReminderSettings(reminder: true).toJson(),
    );
    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    final result = await container
        .read(reminderSettingsProvider.notifier)
        .setReminder(
          false,
          title: 'Cleaning',
          body: 'Tasks',
          confirmation: 'Disabled',
        );

    expect(result, isTrue);
    expect(container.read(reminderSettingsProvider).reminder, isFalse);
    expect(reminders.cancelCalls, 1);
    expect(reminders.scheduleCalls, 0);
    expect(reminders.updateCalls, 1);
    expect(reminders.lastCleaningReminders, isEmpty);
  });

  test('refreshing while reminders are disabled clears scheduled reminders',
      () async {
    final reminders = FakeReminderService();
    final container = createContainer(reminders: reminders);
    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    await container
        .read(reminderSettingsProvider.notifier)
        .refreshCleaningReminders();

    expect(reminders.updateCalls, 1);
    expect(reminders.lastCleaningReminders, isEmpty);
  });

  test('includes only future or today shifts assigned to the current user',
      () async {
    final reminders = FakeReminderService();
    final now = DateTime.now();
    final yesterday = ScheduleDates.key(
      ScheduleDates.addDays(now, -1),
    );
    final today = ScheduleDates.key(now);
    final tomorrow = ScheduleDates.key(
      ScheduleDates.addDays(now, 1),
    );

    final groups = HomeGroupsState(
      groups: const [
        HomeGroup(
          id: 'group-1',
          name: 'My House',
          location: 'Rome',
        ),
      ],
      activeGroup: null,
    );

    final schedule = <String, List<CleaningShift>>{
      yesterday: [
        const CleaningShift(
          room: 'Old room',
          assignedTo: 'Alessia',
          assignedToUid: 'user-1',
        ),
      ],
      today: [
        const CleaningShift(
          room: 'Kitchen',
          task: 'Wash dishes',
          assignedTo: 'Alessia',
          assignedToUid: 'user-1',
        ),
        const CleaningShift(
          room: 'Bathroom',
          assignedTo: 'Alessia',
          assignedToUid: 'user-1',
          isCompleted: true,
        ),
        const CleaningShift(
          room: 'Bedroom',
          assignedTo: 'Other',
          assignedToUid: 'user-2',
        ),
        const CleaningShift(
          room: 'Hall',
          assignedTo: 'Alessia',
          assignedToUid: 'user-1',
        ),
      ],
      tomorrow: [
        const CleaningShift(
          room: 'Living room',
          assignedTo: 'Alessia',
          assignedToUid: 'user-1',
        ),
      ],
    };

    final container = createContainer(
      reminders: reminders,
      groups: groups,
      schedules: {
        'group-1': AsyncData<DatedShiftsMap>(schedule),
      },
      savedSettings: const ReminderSettings(reminder: true).toJson(),
    );
    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    await container
        .read(reminderSettingsProvider.notifier)
        .refreshCleaningReminders();

    expect(reminders.lastCleaningReminders, {
      today: 'Your cleaning shifts: Kitchen - Wash dishes (My House), Hall (My House)',
      tomorrow: 'Your cleaning shifts: Living room (My House)',
    });
  });

  test('uses the profile name when a shift has no assigned UID', () async {
    final reminders = FakeReminderService();
    final today = ScheduleDates.key(DateTime.now());

    final groups = HomeGroupsState(
      groups: const [
        HomeGroup(
          id: 'group-1',
          name: 'Shared House',
          location: 'Milan',
        ),
      ],
      activeGroup: null,
    );

    final schedule = <String, List<CleaningShift>>{
      today: [
        const CleaningShift(
          room: 'Kitchen',
          assignedTo: '  ALESSIA  ',
        ),
        const CleaningShift(
          room: 'Bathroom',
          assignedTo: 'Luca',
        ),
      ],
    };

    final container = createContainer(
      reminders: reminders,
      groups: groups,
      schedules: {
        'group-1': AsyncData<DatedShiftsMap>(schedule),
      },
      profileName: 'Alessia',
      savedSettings: const ReminderSettings(reminder: true).toJson(),
    );
    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    await container
        .read(reminderSettingsProvider.notifier)
        .refreshCleaningReminders();

    expect(reminders.lastCleaningReminders, {
      today: 'Your cleaning shifts: Kitchen (Shared House)',
    });
  });

  test('does not fall back to profile name when another UID is assigned',
      () async {
    final reminders = FakeReminderService();
    final today = ScheduleDates.key(DateTime.now());

    final groups = HomeGroupsState(
      groups: const [
        HomeGroup(
          id: 'group-1',
          name: 'Shared House',
          location: 'Milan',
        ),
      ],
      activeGroup: null,
    );

    final schedule = <String, List<CleaningShift>>{
      today: [
        const CleaningShift(
          room: 'Kitchen',
          assignedTo: 'Alessia',
          assignedToUid: 'user-2',
        ),
      ],
    };

    final container = createContainer(
      reminders: reminders,
      groups: groups,
      schedules: {
        'group-1': AsyncData<DatedShiftsMap>(schedule),
      },
      profileName: 'Alessia',
      savedSettings: const ReminderSettings(reminder: true).toJson(),
    );
    addTearDown(container.dispose);

    container.listen(reminderSettingsProvider, (previous, next) {});

    await container
        .read(reminderSettingsProvider.notifier)
        .refreshCleaningReminders();

    expect(reminders.lastCleaningReminders, isEmpty);
  });
}
