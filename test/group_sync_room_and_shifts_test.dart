import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/cleaning_task.dart';
import 'package:house_duties/services/sync_service.dart';
import 'package:house_duties/utils/schedule_dates.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late GroupSyncService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = GroupSyncService(db: firestore);
  });

  final expectedTasks = [const CleaningTask(name: 'Sweep floor')];

  Map<String, dynamic> shift({
    String room = 'Kitchen',
    bool completed = false,
    String revision = 'revision-1',
  }) {
    return CleaningShift(
      task: 'Sweep floor',
      room: room,
      assignedTo: 'Alessia',
      assignedToUid: 'user-1',
      isCompleted: completed,
      exchangeRevision: revision,
    ).toJson();
  }

  Future<void> createGroup({
    required Map<String, dynamic> cleaningTasks,
    Map<String, dynamic>? calendarSchedule,
    Map<String, dynamic>? weeklySchedule,
  }) async {
    await firestore.collection('groups').doc('group-1').set({
      'cleaningTasks': cleaningTasks,
      'calendarSchedule': ?calendarSchedule,
      'weeklySchedule': ?weeklySchedule,
    });
  }

  Future<Map<String, dynamic>> readGroup() async {
    return (await firestore.collection('groups').doc('group-1').get()).data()!;
  }

  group('updateRoomAndShifts', () {
    test('renames a room and updates future calendar shifts', () async {
      final today = ScheduleDates.dateOnly(DateTime.now());
      final tomorrow = ScheduleDates.addDays(today, 1);

      await createGroup(
        cleaningTasks: {
          'Kitchen': expectedTasks.map((task) => task.toJson()).toList(),
          'Bathroom': [],
        },
        calendarSchedule: {
          ScheduleDates.key(tomorrow): [shift()],
        },
      );

      final result = await service.updateRoomAndShifts(
        'group-1',
        'Kitchen',
        newRoomName: 'New Kitchen',
        expectedTasks: expectedTasks,
      );

      expect(result, isTrue);

      final data = await readGroup();
      final rooms = data['cleaningTasks'] as Map;
      final calendar = data['calendarSchedule'] as Map;
      final updatedShift = calendar[ScheduleDates.key(tomorrow)].single;

      expect(rooms.containsKey('New Kitchen'), isTrue);
      expect(updatedShift['room'], 'New Kitchen');
      expect(updatedShift.containsKey('exchangeRevision'), isFalse);
      expect(updatedShift['assignedTo'], 'Alessia');
      expect(updatedShift['assignedToUid'], 'user-1');
    });

    test('keeps completed future shifts unchanged when renaming', () async {
      final tomorrow = ScheduleDates.addDays(DateTime.now(), 1);
      final key = ScheduleDates.key(tomorrow);

      await createGroup(
        cleaningTasks: {
          'Kitchen': expectedTasks.map((task) => task.toJson()).toList(),
        },
        calendarSchedule: {
          key: [shift(completed: true)],
        },
      );

      await service.updateRoomAndShifts(
        'group-1',
        'Kitchen',
        newRoomName: 'New Kitchen',
        expectedTasks: expectedTasks,
      );

      final data = await readGroup();
      final updatedShift = (data['calendarSchedule'] as Map)[key].single;

      expect(updatedShift['room'], 'Kitchen');
      expect(updatedShift['exchangeRevision'], 'revision-1');
      expect(updatedShift['isCompleted'], isTrue);
    });

    test('removes future shifts when deleting a room', () async {
      final tomorrow = ScheduleDates.addDays(DateTime.now(), 1);
      final key = ScheduleDates.key(tomorrow);

      await createGroup(
        cleaningTasks: {
          'Kitchen': expectedTasks.map((task) => task.toJson()).toList(),
        },
        calendarSchedule: {
          key: [shift()],
        },
      );

      final result = await service.updateRoomAndShifts(
        'group-1',
        'Kitchen',
        expectedTasks: expectedTasks,
      );

      expect(result, isTrue);

      final data = await readGroup();
      expect(data['cleaningTasks'], isNotEmpty);
    });

    test('preserves calendar entries before today', () async {
      final yesterday = ScheduleDates.addDays(DateTime.now(), -1);
      final tomorrow = ScheduleDates.addDays(DateTime.now(), 1);

      final yesterdayKey = ScheduleDates.key(yesterday);
      final tomorrowKey = ScheduleDates.key(tomorrow);

      await createGroup(
        cleaningTasks: {
          'Kitchen': expectedTasks.map((task) => task.toJson()).toList(),
        },
        calendarSchedule: {
          yesterdayKey: [shift()],
          tomorrowKey: [shift()],
        },
      );

      await service.updateRoomAndShifts(
        'group-1',
        'Kitchen',
        newRoomName: 'New Kitchen',
        expectedTasks: expectedTasks,
      );

      final data = await readGroup();
      final calendar = data['calendarSchedule'] as Map;

      expect(calendar[yesterdayKey].single['room'], 'Kitchen');
      expect(calendar[tomorrowKey].single['room'], 'New Kitchen');
    });

    test('rejects a rename when the destination room already exists', () async {
      await createGroup(
        cleaningTasks: {
          'Kitchen': expectedTasks.map((task) => task.toJson()).toList(),
          'Bathroom': [],
        },
      );

      final result = await service.updateRoomAndShifts(
        'group-1',
        'Kitchen',
        newRoomName: 'bathroom',
        expectedTasks: expectedTasks,
      );

      expect(result, isFalse);

      final data = await readGroup();
      expect(data['cleaningTasks'].containsKey('Kitchen'), isTrue);
      expect(data['cleaningTasks'].containsKey('Bathroom'), isTrue);
    });

    test('rejects changes when the expected tasks are outdated', () async {
      await createGroup(
        cleaningTasks: {
          'Kitchen': expectedTasks.map((task) => task.toJson()).toList(),
        },
      );

      await expectLater(
        service.updateRoomAndShifts(
          'group-1',
          'Kitchen',
          newRoomName: 'New Kitchen',
          expectedTasks: const [CleaningTask(name: 'Different task')],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('returns false for an empty group ID or missing room', () async {
      await createGroup(
        cleaningTasks: {
          'Kitchen': expectedTasks.map((task) => task.toJson()).toList(),
        },
      );

      expect(
        await service.updateRoomAndShifts(
          '',
          'Kitchen',
          expectedTasks: expectedTasks,
        ),
        isFalse,
      );

      expect(
        await service.updateRoomAndShifts(
          'group-1',
          'Bedroom',
          expectedTasks: const [],
        ),
        isFalse,
      );
    });

    test('returns false for an empty new room name', () async {
      await createGroup(
        cleaningTasks: {
          'Kitchen': expectedTasks.map((task) => task.toJson()).toList(),
        },
      );

      final result = await service.updateRoomAndShifts(
        'group-1',
        'Kitchen',
        newRoomName: '   ',
        expectedTasks: expectedTasks,
      );

      expect(result, isFalse);
    });
  });
}
