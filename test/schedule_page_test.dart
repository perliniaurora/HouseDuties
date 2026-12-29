import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:io';

import 'package:house_duties/services/storage.dart';
import 'package:house_duties/utils/shift_generator.dart';

import 'package:house_duties/models/calendar_group_data.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/cleaning_task.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';

import 'package:house_duties/services/notifications.dart';

import 'package:house_duties/providers/calendar_schedule_provider.dart';
import 'package:house_duties/providers/cleaning_tasks_provider.dart';
import 'package:house_duties/providers/holidays_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/providers/service_providers.dart';

import 'package:house_duties/screens/schedule/schedule_page.dart';
import 'package:house_duties/screens/schedule/widgets/schedule_calendar.dart';

import 'package:house_duties/services/sync_service.dart';
import 'package:house_duties/utils/schedule_dates.dart';

const _group = HomeGroup(
  id: 'schedule-test',
  name: 'Test home',
  location: 'Parma',
);

const _member = GroupMember(uid: 'user-a', name: 'Alessia');

class _TestGroups extends HomeGroupsNotifier {
  final HomeGroupsState initialState;

  _TestGroups(this.initialState);

  @override
  HomeGroupsState build() => initialState;
}


class _FakeSyncService extends GroupSyncService {
  _FakeSyncService() : super(db: FakeFirebaseFirestore());

  List<CleaningShift>? savedShifts;
  List<CleaningShift>? expectedShifts;
  int? completedShiftIndex;

  List<String> addedAbsenceDates = [];
  List<String> removedAbsenceDates = [];

    ShiftGenerationResult? generationResult;
  ShiftGenerationConfig? savedGenerationConfig;
  DateTime? savedGenerationDate;
  String? generatedGroupId;

  @override
  Future<ShiftGenerationResult> applyGeneratedShifts(
    String groupId, {
    required DateTime selectedDate,
    required ShiftGenerationConfig config,
    Set<String>? excludedDates,
  }) async {
    generatedGroupId = groupId;
    savedGenerationDate = selectedDate;
    savedGenerationConfig = config;

    return generationResult ??
        const ShiftGenerationResult(additions: {}, missingByRoom: {});
  }

  @override
  Future<void> updateCalendarDay(
    String groupId,
    String dateKey,
    List<CleaningShift> shifts, {
    required List<CleaningShift> expectedShifts,
    int? completedShiftIndex,
  }) async {
    savedShifts = List.of(shifts);
    this.expectedShifts = List.of(expectedShifts);
    this.completedShiftIndex = completedShiftIndex;
  }

  @override
  Future<void> setAbsenceRange({
    required String groupId,
    required String uid,
    required List<String> dateKeys,
  }) async {
    addedAbsenceDates = List.of(dateKeys);
  }

  @override
  Future<void> removeAbsenceDate({
    required String groupId,
    required String uid,
    required String dateKey,
  }) async {
    removedAbsenceDates.add(dateKey);
  }
}

class _FailingReminderService extends ReminderService {
  @override
  Future<void> updateCleaningReminders(
    Map<String, String> messages,
  ) async {
    throw Exception('Reminder update failed');
  }
}
class _MemoryAppStorage extends AppStorage {
  _MemoryAppStorage() : super(File('memory.json'), {});

  final Map<String, dynamic> values = {};

  @override
  dynamic read(String key) => values[key];

  @override
  Future<void> write(String key, Object value) async {
    values[key] = value;
  }
}

ProviderScope _scheduleApp({
  _FakeSyncService? syncService,
  ReminderService? reminderService,
_MemoryAppStorage? storage,
bool tasksLoading = false,
  required HomeGroupsState groups,
  Map<String, List<CleaningShift>>? shifts,
  List<GroupMember> members = const [],
  Map<String, Set<String>> absences = const {},
  Map<String, List<CleaningTask>> tasks = const {},
  SchedulePage? page,
}) {
  final now = ScheduleDates.dateOnly(DateTime.now());

  return ProviderScope(
    overrides: [
      homeGroupsProvider.overrideWith(() => _TestGroups(groups)),
      currentUserIdProvider.overrideWithValue('user-a'),
      storageProvider.overrideWithValue(storage ?? _MemoryAppStorage()),
reminderServiceProvider.overrideWithValue(
  reminderService ?? ReminderService(),
),
      syncServiceProvider.overrideWithValue(syncService ?? _FakeSyncService()),
      if (groups.activeGroup != null)
  cleaningTasksForGroupProvider(groups.activeGroup!.id).overrideWith(
    (ref) => tasksLoading
        ? const Stream<Map<String, List<CleaningTask>>>.empty()
        : Stream.value(tasks),
  ),
      if (groups.activeGroup != null)
        calendarGroupDataForGroupProvider(groups.activeGroup!.id).overrideWith(
          (ref) => Stream.value(
            CalendarGroupData(
              shifts: shifts ?? const {},
              members: members,
              absences: absences,
            ),
          ),
        ),
      for (final year in [now.year - 1, now.year, now.year + 1])
        italianHolidaysProvider(year).overrideWith((ref) async => {}),
    ],
    child: MaterialApp(home: page ?? const SchedulePage()),
  );
}

void main() {
  testWidgets('Shows a message when there is no active group', (tester) async {
    await tester.pumpWidget(
      _scheduleApp(
        groups: const HomeGroupsState(groups: [], activeGroup: null),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Select a home group first.'), findsOneWidget);
    expect(find.byType(ScheduleCalendar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Displays the loaded schedule and assigned roommate', (
    tester,
  ) async {
    final today = ScheduleDates.dateOnly(DateTime.now());
    final dayKey = ScheduleDates.key(today);

    await tester.pumpWidget(
      _scheduleApp(
        groups: const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.ready,
        ),
        shifts: {
          dayKey: const [
            CleaningShift(
              room: 'Kitchen',
              task: 'Wash dishes',
              assignedTo: 'Alessia',
              assignedToUid: 'user-a',
            ),
          ],
        },
        members: const [_member],
        tasks: const {
          'Kitchen': [CleaningTask(name: 'Wash dishes')],
        },
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(ScheduleCalendar), findsOneWidget);
    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.textContaining('Assigned to: Alessia'), findsOneWidget);
    expect(find.text('Add Shift'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Can switch between week and month and navigate months', (
    tester,
  ) async {
    final today = ScheduleDates.dateOnly(DateTime.now());

    await tester.pumpWidget(
      _scheduleApp(
        groups: const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.ready,
        ),
        members: const [_member],
      ),
    );

    await tester.pumpAndSettle();

    expect(
      tester.widget<ScheduleCalendar>(find.byType(ScheduleCalendar)).monthView,
      isFalse,
    );

    

    await tester.tap(find.text('Month').first);
    await tester.pumpAndSettle();

    var calendar = tester.widget<ScheduleCalendar>(
      find.byType(ScheduleCalendar),
    );

    expect(calendar.monthView, isTrue);
    expect(ScheduleDates.key(calendar.selectedDate), ScheduleDates.key(today));

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();

    calendar = tester.widget<ScheduleCalendar>(find.byType(ScheduleCalendar));

    expect(calendar.selectedDate, ScheduleDates.changeMonth(today, 1));

  await tester.tap(find.text('Week'));
await tester.pumpAndSettle();

calendar = tester.widget<ScheduleCalendar>(
  find.byType(ScheduleCalendar),
);

expect(calendar.monthView, isFalse);
expect(calendar.selectedDate, ScheduleDates.changeMonth(today, 1));

await tester.tap(find.byTooltip('Next week'));
await tester.pumpAndSettle();

calendar = tester.widget<ScheduleCalendar>(
  find.byType(ScheduleCalendar),
);

expect(
  calendar.selectedDate,
  ScheduleDates.addDays(ScheduleDates.changeMonth(today, 1), 7),
);
expect(tester.takeException(), isNull);

  });

  testWidgets('Room info button calls onOpenRoom', (tester) async {
    final today = ScheduleDates.dateOnly(DateTime.now());
    final dayKey = ScheduleDates.key(today);

    String? openedRoom;

    await tester.pumpWidget(
      _scheduleApp(
        groups: const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.ready,
        ),
        shifts: {
          dayKey: const [
            CleaningShift(
              room: 'Kitchen',
              task: 'Wash dishes',
              assignedTo: 'Alessia',
              assignedToUid: 'user-a',
            ),
          ],
        },
        members: const [_member],
        page: SchedulePage(onOpenRoom: (room) => openedRoom = room),
      ),
    );

    await tester.pumpAndSettle();

    final infoButton = find.byTooltip('View room tasks');
    await tester.ensureVisible(infoButton);
    await tester.tap(infoButton);
    await tester.pumpAndSettle();

    expect(openedRoom, 'Kitchen');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Absences button opens the absences dialog', (tester) async {
    await tester.pumpWidget(
      _scheduleApp(
        groups: const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.ready,
        ),
        members: const [_member],
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Absences'));
    await tester.pumpAndSettle();

    expect(find.text('Absences & vacations'), findsOneWidget);
    expect(find.text('Your upcoming absences'), findsOneWidget);
    expect(find.text('No upcoming absences.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


testWidgets('Saving absences adds the selected default date range', (
  tester,
) async {
  final fakeSync = _FakeSyncService();
  final today = ScheduleDates.dateOnly(DateTime.now());
  final todayKey = ScheduleDates.key(today);

  await tester.pumpWidget(
    _scheduleApp(
      syncService: fakeSync,
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      members: const [_member],
    ),
  );

  await tester.pumpAndSettle();

  await tester.tap(find.text('Absences'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();

  expect(fakeSync.addedAbsenceDates, [todayKey]);
  expect(fakeSync.removedAbsenceDates, isEmpty);
  expect(find.text('Absences & vacations'), findsNothing);
  expect(tester.takeException(), isNull);
});

testWidgets('Saving absences removes a previously scheduled date', (
  tester,
) async {
  final fakeSync = _FakeSyncService();
  final tomorrow = ScheduleDates.addDays(
    ScheduleDates.dateOnly(DateTime.now()),
    1,
  );
  final tomorrowKey = ScheduleDates.key(tomorrow);

  await tester.pumpWidget(
    _scheduleApp(
      syncService: fakeSync,
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      members: const [_member],
      absences: {
        tomorrowKey: {'user-a'},
      },
    ),
  );

  await tester.pumpAndSettle();

  await tester.tap(find.text('Absences'));
  await tester.pumpAndSettle();

  await tester.tap(find.byTooltip('Delete absence'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Delete'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();

  expect(fakeSync.removedAbsenceDates, [tomorrowKey]);
  expect(fakeSync.addedAbsenceDates, isEmpty);
  expect(find.text('Absences & vacations'), findsNothing);
  expect(tester.takeException(), isNull);
});


  testWidgets('Displays an empty message when a day has no shifts', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scheduleApp(
        groups: const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.ready,
        ),
        shifts: const {},
        members: const [_member],
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('No shifts scheduled for this day.'), findsWidgets);
    expect(find.text('Add Shift'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Completing a shift saves the updated shift', (tester) async {
    final today = ScheduleDates.dateOnly(DateTime.now());
    final dayKey = ScheduleDates.key(today);
    final fakeSync = _FakeSyncService();

    await tester.pumpWidget(
      _scheduleApp(
        groups: const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.ready,
        ),
        syncService: fakeSync,
        shifts: {
          dayKey: const [
            CleaningShift(
              room: 'Kitchen',
              task: 'Wash dishes',
              assignedTo: 'Alessia',
              assignedToUid: 'user-a',
            ),
          ],
        },
        members: const [_member],
        tasks: const {
          'Kitchen': [CleaningTask(name: 'Wash dishes')],
        },
      ),
    );

    await tester.pumpAndSettle();

    final checkbox = find.byType(Checkbox).first;
    await tester.ensureVisible(checkbox);
    await tester.tap(checkbox);
    await tester.pumpAndSettle();

    expect(fakeSync.savedShifts, isNotNull);
    expect(fakeSync.savedShifts, hasLength(1));
    expect(fakeSync.savedShifts!.first.isCompleted, isTrue);
    expect(fakeSync.expectedShifts!.first.isCompleted, isFalse);
    expect(fakeSync.completedShiftIndex, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Unassigned shift cannot be marked as completed', (tester) async {
    final today = ScheduleDates.dateOnly(DateTime.now());
    final dayKey = ScheduleDates.key(today);
    final fakeSync = _FakeSyncService();

    await tester.pumpWidget(
      _scheduleApp(
        groups: const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.ready,
        ),
        syncService: fakeSync,
        shifts: {
          dayKey: const [
            CleaningShift(
              room: 'Kitchen',
              task: 'Wash dishes',
              assignedTo: '',
              assignedToUid: '',
            ),
          ],
        },
        members: const [_member],
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Kitchen'), findsOneWidget);
    expect(
      find.textContaining('Unassigned — waiting for an available roommate.'),
      findsOneWidget,
    );

    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox).first);

    expect(checkbox.onChanged, isNull);

    expect(fakeSync.savedShifts, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Displays the names of roommates absent today', (tester) async {
  final today = ScheduleDates.dateOnly(DateTime.now());
  final dayKey = ScheduleDates.key(today);

  await tester.pumpWidget(
    _scheduleApp(
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      members: const [
        GroupMember(uid: 'user-a', name: 'Alessia'),
        GroupMember(uid: 'user-b', name: 'Marco'),
      ],
      absences: {
        dayKey: {'user-b', 'user-a'},
      },
    ),
  );

  await tester.pumpAndSettle();

  expect(find.textContaining('Alessia and Marco are absent'), findsOneWidget);
  expect(tester.takeException(), isNull);
});

testWidgets('Auto-generate warns when there are no real roommates', (
  tester,
) async {
  await tester.pumpWidget(
    _scheduleApp(
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      members: const [
        GroupMember(uid: 'legacy_old', name: 'Old member'),
        GroupMember(uid: 'local_guest', name: 'Guest'),
      ],
      tasks: const {
        'Kitchen': [CleaningTask(name: 'Wash dishes')],
      },
    ),
  );

  await tester.pumpAndSettle();
  await tester.tap(find.text('Auto-generate'));
  await tester.pump();

  expect(
    find.text('No real roommates in this group to assign shifts to.'),
    findsOneWidget,
  );
  expect(find.byType(AlertDialog), findsNothing);
  expect(tester.takeException(), isNull);
});

testWidgets('Auto-generate warns when there are no rooms', (tester) async {
  await tester.pumpWidget(
    _scheduleApp(
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      members: const [_member],
      tasks: const {},
    ),
  );

  await tester.pumpAndSettle();
  await tester.tap(find.text('Auto-generate'));
  await tester.pump();

  expect(
    find.text('Add at least one room in Tasks first.'),
    findsOneWidget,
  );
  expect(find.byType(AlertDialog), findsNothing);
  expect(tester.takeException(), isNull);
});

testWidgets('Auto-generate warns when room data is still loading', (
  tester,
) async {
  await tester.pumpWidget(
    _scheduleApp(
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      members: const [_member],
      tasksLoading: true,
    ),
  );

  await tester.pumpAndSettle();

  await tester.tap(find.text('Auto-generate'));
  await tester.pump();

  expect(
    find.text('Loading calendar, rooms and roommates. Try again.'),
    findsOneWidget,
  );
  expect(find.byType(AlertDialog), findsNothing);
  expect(tester.takeException(), isNull);
});

testWidgets('Auto-generate submits the selected configuration', (
  tester,
) async {
  final sync = _FakeSyncService();

  await tester.pumpWidget(
    _scheduleApp(
      syncService: sync,
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      members: const [_member],
      tasks: const {
        'Kitchen': [CleaningTask(name: 'Wash dishes')],
      },
    ),
  );

  await tester.pumpAndSettle();

  await tester.tap(find.text('Auto-generate'));
  await tester.pumpAndSettle();

  expect(find.text('Auto-generate shifts'), findsOneWidget);
  expect(find.text('Cleanings per room this week'), findsOneWidget);

  await tester.tap(
  find.descendant(
    of: find.byType(AlertDialog),
    matching: find.text('Month'),
  ).first,
);
  await tester.pumpAndSettle();

  expect(find.text('Cleanings per room this month'), findsOneWidget);

  await tester.tap(find.text('Generate'));
  await tester.pumpAndSettle();

  expect(sync.generatedGroupId, _group.id);
  expect(sync.savedGenerationConfig, isNotNull);
  expect(
    sync.savedGenerationConfig!.scope,
    ShiftGenerationScope.month,
  );
  expect(
    sync.savedGenerationConfig!.repetitionsByRoom,
    {'Kitchen': 1},
  );
  expect(sync.savedGenerationConfig!.avoidItalianHolidays, isFalse);
  expect(sync.savedGenerationDate, isNotNull);
  expect(find.text('Frequencies already met.'), findsOneWidget);
  expect(tester.takeException(), isNull);
});



testWidgets('Edit shifts opens the day shifts panel', (tester) async {
  final today = ScheduleDates.dateOnly(DateTime.now());
  final dayKey = ScheduleDates.key(today);

  await tester.pumpWidget(
    _scheduleApp(
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      shifts: {
        dayKey: const [
          CleaningShift(
            room: 'Kitchen',
            task: 'Wash dishes',
            assignedTo: 'Alessia',
            assignedToUid: 'user-a',
          ),
        ],
      },
      members: const [_member],
    ),
  );

  await tester.pumpAndSettle();

  final menu = find.byIcon(Icons.more_vert);
expect(menu, findsOneWidget);
  await tester.ensureVisible(menu);
  await tester.tap(menu);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Edit shifts'));
  await tester.pumpAndSettle();

  expect(
  find.textContaining('Edit shifts —'),
  findsOneWidget,
);
expect(
  find.text('Tap the edit icon to modify a shift.'),
  findsOneWidget,
);
expect(tester.takeException(), isNull);
});

testWidgets('Delete shifts opens the day shifts panel in delete mode', (
  tester,
) async {
  final today = ScheduleDates.dateOnly(DateTime.now());
  final dayKey = ScheduleDates.key(today);

  await tester.pumpWidget(
    _scheduleApp(
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      shifts: {
        dayKey: const [
          CleaningShift(
            room: 'Kitchen',
            task: 'Wash dishes',
            assignedTo: 'Alessia',
            assignedToUid: 'user-a',
          ),
        ],
      },
      members: const [_member],
    ),
  );

  await tester.pumpAndSettle();

final menu = find.byIcon(Icons.more_vert);
expect(menu, findsOneWidget);

await tester.ensureVisible(menu);
await tester.tap(menu);
await tester.pumpAndSettle();

expect(find.text('Delete shifts'), findsOneWidget);

await tester.tap(find.text('Delete shifts'));
await tester.pumpAndSettle();

expect(
  find.textContaining('Delete shifts —'),
  findsOneWidget,
);
expect(
  find.text('Tap the trash icon to remove a shift from this day.'),
  findsOneWidget,
);
expect(
  find.byTooltip('Delete shift'),
  findsOneWidget,
);
expect(tester.takeException(), isNull);
});

testWidgets(
  'Shows a warning when reminders fail after deleting a shift',
  (tester) async {
    final today = ScheduleDates.dateOnly(DateTime.now());
    final dayKey = ScheduleDates.key(today);

    final storage = _MemoryAppStorage();
    storage.values['reminderSettings'] = {
      'reminder': true,
      'weatherAlerts': false,
    };

    await tester.pumpWidget(
      _scheduleApp(
        groups: const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.ready,
        ),
        storage: storage,
        reminderService: _FailingReminderService(),
        shifts: {
          dayKey: const [
            CleaningShift(
              room: 'Kitchen',
              task: 'Wash dishes',
              assignedTo: 'Alessia',
              assignedToUid: 'user-a',
            ),
          ],
        },
        members: const [_member],
      ),
    );

    await tester.pumpAndSettle();

    // Open the schedule menu.
    final menu = find.byIcon(Icons.more_vert);
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();

    // Open the delete shifts panel.
    await tester.tap(find.text('Delete shifts'));
    await tester.pumpAndSettle();

    // Select the shift to delete.
    await tester.tap(find.byTooltip('Delete shift'));
    await tester.pumpAndSettle();

    // Confirm deletion.
    expect(find.text('Delete shift?'), findsOneWidget);

    await tester.tap(
      find.widgetWithText(FilledButton, 'Delete'),
    );
    await tester.pumpAndSettle();

    // The shift is saved, but reminder refresh fails.
    expect(
      find.text(
        'Shift saved, but reminders could not be updated.',
      ),
      findsOneWidget,
    );

    expect(tester.takeException(), isNull);
  },
);


testWidgets('Cancelling shift deletion does not save changes', (
  tester,
) async {
  final today = ScheduleDates.dateOnly(DateTime.now());
  final dayKey = ScheduleDates.key(today);
  final fakeSync = _FakeSyncService();

  await tester.pumpWidget(
    _scheduleApp(
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
      syncService: fakeSync,
      shifts: {
        dayKey: const [
          CleaningShift(
            room: 'Kitchen',
            task: 'Wash dishes',
            assignedTo: 'Alessia',
            assignedToUid: 'user-a',
          ),
        ],
      },
      members: const [_member],
    ),
  );

  await tester.pumpAndSettle();

  // Open the delete shifts panel.
  final menu = find.byIcon(Icons.more_vert);
  await tester.ensureVisible(menu);
  await tester.tap(menu);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Delete shifts'));
  await tester.pumpAndSettle();

  // Open the confirmation dialog.
  await tester.tap(find.byTooltip('Delete shift'));
  await tester.pumpAndSettle();

  expect(find.text('Delete shift?'), findsOneWidget);

  // Cancel the deletion.
  await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Delete shift?'), findsNothing);
  expect(fakeSync.savedShifts, isNull);
  expect(fakeSync.expectedShifts, isNull);
  expect(tester.takeException(), isNull);
});


testWidgets('Schedule refreshes when app resumes', (tester) async {
  await tester.pumpWidget(
    _scheduleApp(
      groups: const HomeGroupsState(
        groups: [_group],
        activeGroup: _group,
        syncStatus: GroupSyncStatus.ready,
      ),
    ),
  );

  await tester.pumpAndSettle();

  tester.binding.handleAppLifecycleStateChanged(
    AppLifecycleState.inactive,
  );
  tester.binding.handleAppLifecycleStateChanged(
    AppLifecycleState.resumed,
  );

  await tester.pump();

  expect(find.text('Schedule'), findsOneWidget);
  expect(tester.takeException(), isNull);
});

}
