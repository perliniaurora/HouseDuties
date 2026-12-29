import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/services/sync_service.dart';
import 'package:house_duties/utils/schedule_dates.dart';
import 'package:house_duties/utils/shift_generator.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late GroupSyncService service;

  final tomorrow = ScheduleDates.key(ScheduleDates.addDays(DateTime.now(), 1));

  final assignedShift = CleaningShift(
    room: 'Kitchen',
    task: 'Clean kitchen',
    assignedTo: 'Aurora',
    assignedToUid: 'user-1',
  );

  final completedShift = assignedShift.copyWith(isCompleted: true);

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = GroupSyncService(db: firestore);
  });

  Future<void> createGroup({
    Map<String, dynamic>? calendar,
    Object? cleaningTasks,
    List<String> members = const ['user-1', 'user-2'],
  }) async {
    await firestore.collection('groups').doc('group-1').set({
      'memberUids': members,
      'memberNames': {'user-1': 'Aurora', 'user-2': 'Bianca'},
      'roommates': [],
      'cleaningTasks': cleaningTasks ?? {'Kitchen': []},
      'calendarSchedule': calendar ?? <String, dynamic>{},
      'absences': <String, dynamic>{},
    });
  }

  Future<Map<String, dynamic>> readGroup() async {
    return (await firestore.collection('groups').doc('group-1').get()).data()!;
  }

  group('updateCalendarDay', () {
    test('creates a calendar day with assigned shifts', () async {
      await createGroup();

      await service.updateCalendarDay('group-1', tomorrow, [
        assignedShift,
      ], expectedShifts: const []);

      final calendar = (await readGroup())['calendarSchedule'] as Map;
      final shifts = calendar[tomorrow] as List;

      expect(shifts, hasLength(1));
      expect(shifts.first['room'], 'Kitchen');
      expect(shifts.first['assignedToUid'], 'user-1');
    });

    test('removes a calendar day when its shifts become empty', () async {
      await createGroup(
        calendar: {
          tomorrow: [assignedShift.toJson()],
        },
      );

      await service.updateCalendarDay(
        'group-1',
        tomorrow,
        const [],
        expectedShifts: [assignedShift],
      );

      final calendar = (await readGroup())['calendarSchedule'] as Map;
      expect(calendar.containsKey(tomorrow), isFalse);
    });

    test('rejects an invalid date key', () async {
      await createGroup();

      await expectLater(
        service.updateCalendarDay(
          'group-1',
          'not-a-date',
          const [],
          expectedShifts: const [],
        ),
        throwsArgumentError,
      );
    });

    test('rejects updates when the group does not exist', () async {
      await expectLater(
        service.updateCalendarDay(
          'missing-group',
          tomorrow,
          const [],
          expectedShifts: const [],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects updates when expected shifts have changed', () async {
      await createGroup(
        calendar: {
          tomorrow: [assignedShift.toJson()],
        },
      );

      await expectLater(
        service.updateCalendarDay(
          'group-1',
          tomorrow,
          const [],
          expectedShifts: const [],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects completing an unassigned shift', () async {
      const unassigned = CleaningShift(
        room: 'Kitchen',
        task: 'Clean kitchen',
        assignedTo: '',
        assignedToUid: '',
      );

      await createGroup(
        calendar: {
          tomorrow: [unassigned.toJson()],
        },
      );

      await expectLater(
        service.updateCalendarDay(
          'group-1',
          tomorrow,
          [unassigned.copyWith(isCompleted: true)],
          expectedShifts: [unassigned],
          completedShiftIndex: 0,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects a shift assigned to an unregistered member', () async {
      await createGroup();

      final invalidShift = CleaningShift(
        room: 'Kitchen',
        task: 'Clean kitchen',
        assignedTo: 'Unknown',
        assignedToUid: 'unknown-user',
      );

      await expectLater(
        service.updateCalendarDay('group-1', tomorrow, [
          invalidShift,
        ], expectedShifts: const []),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('applyGeneratedShifts', () {
    const config = ShiftGenerationConfig(
      scope: ShiftGenerationScope.week,
      repetitionsByRoom: {'Kitchen': 1},
    );

    test('rejects an empty group ID', () async {
      await expectLater(
        service.applyGeneratedShifts(
          '',
          selectedDate: DateTime.now(),
          config: config,
        ),
        throwsArgumentError,
      );
    });

    test('requires loaded holiday dates when avoiding holidays', () async {
      const holidayConfig = ShiftGenerationConfig(
        scope: ShiftGenerationScope.week,
        repetitionsByRoom: {'Kitchen': 1},
        avoidItalianHolidays: true,
      );

      await expectLater(
        service.applyGeneratedShifts(
          'group-1',
          selectedDate: DateTime.now(),
          config: holidayConfig,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects a group that does not exist', () async {
      await expectLater(
        service.applyGeneratedShifts(
          'missing-group',
          selectedDate: DateTime.now(),
          config: config,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects a group without a calendar', () async {
      await createGroup();
      await firestore.collection('groups').doc('group-1').update({
        'calendarSchedule': null,
      });

      await expectLater(
        service.applyGeneratedShifts(
          'group-1',
          selectedDate: DateTime.now(),
          config: config,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects generation when a requested room no longer exists', () async {
      await createGroup(cleaningTasks: <String, dynamic>{});

      await expectLater(
        service.applyGeneratedShifts(
          'group-1',
          selectedDate: DateTime.now(),
          config: config,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('generates and persists new shifts', () async {
      await createGroup();

      final result = await service.applyGeneratedShifts(
        'group-1',
        selectedDate: DateTime.now(),
        config: config,
      );

      expect(result.addedCount, 1);
      expect(result.additions, isNotEmpty);

      final calendar = (await readGroup())['calendarSchedule'] as Map;
      final generated = calendar.values
          .expand((value) => value as List)
          .toList();

      expect(generated, hasLength(1));
      expect(generated.first['room'], 'Kitchen');
      expect(generated.first['assignedToUid'], isNotEmpty);
    });

    test('returns without adding shifts when repetition is zero', () async {
      await createGroup();

      const noGeneration = ShiftGenerationConfig(
        scope: ShiftGenerationScope.week,
        repetitionsByRoom: {'Kitchen': 0},
      );

      final result = await service.applyGeneratedShifts(
        'group-1',
        selectedDate: DateTime.now(),
        config: noGeneration,
      );

      expect(result.addedCount, 0);
      expect(result.additions, isEmpty);
      expect((await readGroup())['calendarSchedule'], isEmpty);
    });
  });

  group('removeAbsenceDate additional cases', () {
    test('rejects removal when the group does not exist', () async {
      await expectLater(
        service.removeAbsenceDate(
          groupId: 'missing-group',
          uid: 'user-1',
          dateKey: tomorrow,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects removal for an unregistered member', () async {
      await createGroup();

      await expectLater(
        service.removeAbsenceDate(
          groupId: 'group-1',
          uid: 'unknown-user',
          dateKey: tomorrow,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('does nothing when the requested absence does not exist', () async {
      await createGroup();

      await service.removeAbsenceDate(
        groupId: 'group-1',
        uid: 'user-1',
        dateKey: tomorrow,
      );

      expect((await readGroup())['absences'], isEmpty);
    });

    test('ignores empty group ID and UID', () async {
      await createGroup();

      await service.removeAbsenceDate(
        groupId: '',
        uid: 'user-1',
        dateKey: tomorrow,
      );

      await service.removeAbsenceDate(
        groupId: 'group-1',
        uid: '',
        dateKey: tomorrow,
      );

      expect((await readGroup())['absences'], isEmpty);
    });
  });
}
