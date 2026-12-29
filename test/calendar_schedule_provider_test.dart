import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:house_duties/models/calendar_group_data.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';

import 'package:house_duties/providers/calendar_schedule_provider.dart';
import 'package:house_duties/providers/holidays_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/service_providers.dart';

import 'package:house_duties/services/holiday_api.dart';
import 'package:house_duties/services/sync_service.dart';

import 'package:house_duties/utils/shift_generator.dart';

const firstGroup = HomeGroup(
  id: 'group-a',
  name: 'Casa A',
  location: 'Parma',
);

const secondGroup = HomeGroup(
  id: 'group-b',
  name: 'Casa B',
  location: 'Milano',
);

const initialShift = CleaningShift(
  room: 'Kitchen',
  task: 'Wash dishes',
  assignedTo: 'Alessia',
  assignedToUid: 'user-a',
  exchangeRevision: 'revision-1',
);

const anotherShift = CleaningShift(
  room: 'Bathroom',
  task: 'Clean sink',
  assignedTo: 'Aurora',
  assignedToUid: 'user-b',
);

class TestGroups extends HomeGroupsNotifier {
  final HomeGroupsState initialState;

  TestGroups(this.initialState);

  @override
  HomeGroupsState build() => initialState;
}

class FakeSyncService extends GroupSyncService {
  FakeSyncService() : super(db: FakeFirebaseFirestore());

  String? updatedGroupId;
  String? updatedDate;
  List<CleaningShift>? updatedShifts;
  List<CleaningShift>? expectedShifts;
  int? completedShiftIndex;
  int updateCalls = 0;

  String? generatedGroupId;
  DateTime? generatedDate;
  ShiftGenerationConfig? generatedConfig;
  Set<String>? generatedExcludedDates;
  int generationCalls = 0;

  ShiftGenerationResult generationResult = const ShiftGenerationResult(
    additions: {},
    missingByRoom: {},
  );

  @override
  Future<void> updateCalendarDay(
    String groupId,
    String dateKey,
    List<CleaningShift> shifts, {
    required List<CleaningShift> expectedShifts,
    int? completedShiftIndex,
  }) async {
    updateCalls++;
    updatedGroupId = groupId;
    updatedDate = dateKey;
    updatedShifts = List.of(shifts);
    this.expectedShifts = List.of(expectedShifts);
    this.completedShiftIndex = completedShiftIndex;
  }

  @override
  Future<ShiftGenerationResult> applyGeneratedShifts(
    String groupId, {
    required DateTime selectedDate,
    required ShiftGenerationConfig config,
    Set<String>? excludedDates,
  }) async {
    generationCalls++;
    generatedGroupId = groupId;
    generatedDate = selectedDate;
    generatedConfig = config;
    generatedExcludedDates = excludedDates;
    return generationResult;
  }
}

class FakeHolidayService extends HolidayService {
  FakeHolidayService();

  final requestedDates = <DateTime>[];

  @override
  Future<Map<String, String>> forDates(Iterable<DateTime> dates) async {
    requestedDates
      ..clear()
      ..addAll(dates);

    return {'2027-01-01': 'Capodanno'};
  }
}

ProviderContainer createContainer({
  required FakeSyncService sync,
  required HomeGroupsState groups,
  required Map<String, List<CleaningShift>> schedules,
  FakeHolidayService? holidays,
}) {
  return ProviderContainer(
    overrides: [
      homeGroupsProvider.overrideWith(() => TestGroups(groups)),
      syncServiceProvider.overrideWith((ref) => sync),
      if (holidays != null)
        holidayServiceProvider.overrideWith((ref) => holidays),
      for (final group in groups.groups)
        calendarGroupDataForGroupProvider(group.id).overrideWith(
          (ref) => Stream.value(
            CalendarGroupData(
              shifts: schedules,
              members: const [],
              absences: const {},
            ),
          ),
        ),
    ],
  );
}

Future<void> loadCalendar(
  ProviderContainer container,
  String groupId,
) async {
  final subscription = container.listen(
    calendarScheduleProvider,
    (previous, next) {},
  );

  await container.read(calendarGroupDataForGroupProvider(groupId).future);

  // Keep the notifier subscribed for the duration of the test.
  // The subscription is closed when the container is disposed.
  container.read(calendarScheduleProvider);
  subscription.close();
}

void main() {
  final groupState = HomeGroupsState(
    groups: const [firstGroup],
    activeGroup: firstGroup,
    syncStatus: GroupSyncStatus.ready,
  );

  const day = '2027-01-05';

  final schedule = {
    day: <CleaningShift>[initialShift],
  };

  group('CalendarScheduleNotifier - modifiche ai turni', () {
    test('addShift aggiunge un turno al giorno corretto', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      await container
          .read(calendarScheduleProvider.notifier)
          .addShift(firstGroup, day, anotherShift);

      expect(sync.updateCalls, 1);
      expect(sync.updatedGroupId, firstGroup.id);
      expect(sync.updatedDate, day);
      expect(sync.expectedShifts, [initialShift]);
      expect(sync.updatedShifts, [initialShift, anotherShift]);
      expect(sync.completedShiftIndex, isNull);
    });

    test('setShiftCompleted completa il turno e passa il suo indice', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      await container
          .read(calendarScheduleProvider.notifier)
          .setShiftCompleted(firstGroup, day, 0, true);

      expect(sync.updateCalls, 1);
      expect(sync.completedShiftIndex, 0);
      expect(sync.updatedShifts!.single.isCompleted, isTrue);
      expect(sync.updatedShifts!.single.room, 'Kitchen');
    });

    test('riporta un turno a non completato senza indice completamento', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: {
          day: [initialShift.copyWith(isCompleted: true)],
        },
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      await container
          .read(calendarScheduleProvider.notifier)
          .setShiftCompleted(firstGroup, day, 0, false);

      expect(sync.updatedShifts!.single.isCompleted, isFalse);
      expect(sync.completedShiftIndex, isNull);
    });

    test('updateShift sostituisce il turno selezionato', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      await container
          .read(calendarScheduleProvider.notifier)
          .updateShift(firstGroup, day, 0, anotherShift);

      expect(sync.updatedShifts, [anotherShift]);
      expect(sync.expectedShifts, [initialShift]);
    });

    test('deleteShift rimuove il turno selezionato', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: {
          day: [initialShift, anotherShift],
        },
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      await container
          .read(calendarScheduleProvider.notifier)
          .deleteShift(firstGroup, day, 0);

      expect(sync.updatedShifts, [anotherShift]);
      expect(sync.expectedShifts, [initialShift, anotherShift]);
    });

    test('scheduleFor restituisce il calendario del gruppo', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      expect(
        container
            .read(calendarScheduleProvider.notifier)
            .scheduleFor(firstGroup)![day],
        [initialShift],
      );
    });
  });

  group('CalendarScheduleNotifier - errori', () {
    test('rifiuta un gruppo senza ID', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      const invalidGroup = HomeGroup(
        id: '',
        name: 'Invalid',
        location: '',
      );

      await expectLater(
        container
            .read(calendarScheduleProvider.notifier)
            .addShift(invalidGroup, day, anotherShift),
        throwsArgumentError,
      );

      expect(sync.updateCalls, 0);
    });

    test('rifiuta una data non valida', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      await expectLater(
        container
            .read(calendarScheduleProvider.notifier)
            .addShift(firstGroup, '2027-02-30', anotherShift),
        throwsArgumentError,
      );

      expect(sync.updateCalls, 0);
    });

    test('rifiuta un indice negativo', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      await expectLater(
        container
            .read(calendarScheduleProvider.notifier)
            .deleteShift(firstGroup, day, -1),
        throwsStateError,
      );

      expect(sync.updateCalls, 0);
    });

    test('rifiuta un indice oltre il numero di turni', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      await expectLater(
        container
            .read(calendarScheduleProvider.notifier)
            .setShiftCompleted(firstGroup, day, 4, true),
        throwsStateError,
      );

      expect(sync.updateCalls, 0);
    });

    test('rifiuta la generazione con gruppo non valido', () async {
      final sync = FakeSyncService();
      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      const invalidGroup = HomeGroup(
        id: '',
        name: 'Invalid',
        location: '',
      );

      await expectLater(
        container
            .read(calendarScheduleProvider.notifier)
            .generateAndSaveShifts(
              invalidGroup,
              selectedDate: DateTime(2027, 1, 5),
              config: const ShiftGenerationConfig(
                scope: ShiftGenerationScope.week,
                repetitionsByRoom: {'Kitchen': 1},
              ),
            ),
        throwsStateError,
      );

      expect(sync.generationCalls, 0);
    });
  });

  group('CalendarScheduleNotifier - generazione', () {
    test('genera i turni senza richiedere le festività', () async {
      final sync = FakeSyncService();
      const config = ShiftGenerationConfig(
        scope: ShiftGenerationScope.week,
        repetitionsByRoom: {'Kitchen': 2},
      );

      final expectedResult = ShiftGenerationResult(
        additions: {
          day: [anotherShift],
        },
        missingByRoom: const {},
      );
      sync.generationResult = expectedResult;

      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      final result = await container
          .read(calendarScheduleProvider.notifier)
          .generateAndSaveShifts(
            firstGroup,
            selectedDate: DateTime(2027, 1, 5),
            config: config,
          );

      expect(result, same(expectedResult));
      expect(sync.generationCalls, 1);
      expect(sync.generatedGroupId, firstGroup.id);
      expect(sync.generatedConfig, same(config));
      expect(sync.generatedExcludedDates, isEmpty);
    });

    test('carica le festività quando richiesto', () async {
      final sync = FakeSyncService();
      final holidays = FakeHolidayService();

      const config = ShiftGenerationConfig(
        scope: ShiftGenerationScope.week,
        repetitionsByRoom: {'Kitchen': 2},
        avoidItalianHolidays: true,
      );

      final container = createContainer(
        sync: sync,
        groups: groupState,
        schedules: schedule,
        holidays: holidays,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      await container
          .read(calendarScheduleProvider.notifier)
          .generateAndSaveShifts(
            firstGroup,
            selectedDate: DateTime(2027, 1, 5),
            config: config,
          );

      expect(holidays.requestedDates, isNotEmpty);
      expect(sync.generationCalls, 1);
      expect(sync.generatedExcludedDates, {'2027-01-01'});
    });

    test('rifiuta la generazione se nel frattempo cambia gruppo attivo', () async {
      final sync = FakeSyncService();

      final groups = HomeGroupsState(
        groups: const [firstGroup, secondGroup],
        activeGroup: firstGroup,
        syncStatus: GroupSyncStatus.ready,
      );

      final container = createContainer(
        sync: sync,
        groups: groups,
        schedules: schedule,
      );
      addTearDown(container.dispose);

      await loadCalendar(container, firstGroup.id);

      container
          .read(homeGroupsProvider.notifier)
          .selectGroup(secondGroup);

      await expectLater(
        container
            .read(calendarScheduleProvider.notifier)
            .generateAndSaveShifts(
              firstGroup,
              selectedDate: DateTime(2027, 1, 5),
              config: const ShiftGenerationConfig(
                scope: ShiftGenerationScope.week,
                repetitionsByRoom: {'Kitchen': 1},
              ),
            ),
        throwsStateError,
      );

      expect(sync.generationCalls, 0);
    });
  });
}
