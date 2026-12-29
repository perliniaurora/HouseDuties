import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/services/sync_service.dart';
import 'package:house_duties/utils/schedule_dates.dart';

CleaningShift makeShift({
  required String room,
  required String assignedTo,
  required String uid,
  bool completed = false,
}) {
  return CleaningShift(
    room: room,
    task: 'Clean $room',
    assignedTo: assignedTo,
    assignedToUid: uid,
    isCompleted: completed,
    exchangeRevision: 'revision-1',
  );
}

void main() {
  late FakeFirebaseFirestore firestore;
  late GroupSyncService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = GroupSyncService(db: firestore);
  });

  group('GroupSyncService - member removal', () {
    test('removes member from arrays and adjusts unfinished shifts', () async {
      final today = ScheduleDates.dateOnly(DateTime.now());
      final tomorrow = ScheduleDates.addDays(today, 1);

      final todayKey = ScheduleDates.key(today);
      final tomorrowKey = ScheduleDates.key(tomorrow);

      final unfinished = makeShift(
        room: 'Kitchen',
        assignedTo: 'Aurora',
        uid: 'a',
      );
      final completed = makeShift(
        room: 'Bathroom',
        assignedTo: 'Aurora',
        uid: 'a',
        completed: true,
      );
      final future = makeShift(
        room: 'Living Room',
        assignedTo: 'Aurora',
        uid: 'a',
      );

      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['a', 'b'],
        'memberNames': {'a': 'Aurora', 'b': 'Bianca'},
        'roommates': ['Aurora', 'Bianca'],
        'memberAvatars': {'a': 'avatar:ochre:sun', 'b': 'avatar:plum:pet'},
        'absences': {
          todayKey: ['a'],
          tomorrowKey: ['a'],
        },
        'calendarSchedule': {
          todayKey: [unfinished.toJson(), completed.toJson()],
          tomorrowKey: [future.toJson()],
        },
      });

      await service.removeMemberFromGroup(
        groupId: 'group-1',
        uid: 'a',
        displayName: 'Aurora',
      );

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(data['memberUids'], ['b']);
      expect(data['roommates'], ['Bianca']);

      // FakeFirebaseFirestore merges nested maps instead of replacing them.
      // Check the remaining avatar, but don't assert removed map keys here.
      expect((data['memberAvatars'] as Map)['b'], 'avatar:plum:pet');

      final absences = data['absences'] as Map;
      expect(absences[todayKey], ['a']);
      expect(absences[tomorrowKey], ['a']);

      final calendar = data['calendarSchedule'] as Map;
      final todayShifts = calendar[todayKey] as List;
      final tomorrowShifts = calendar[tomorrowKey] as List;

      final reassigned = todayShifts[0] as Map;
      expect(reassigned['assignedTo'], 'Bianca');
      expect(reassigned['assignedToUid'], 'b');
      expect(reassigned['task'], 'Clean Kitchen');
      expect(reassigned['room'], 'Kitchen');
      expect(reassigned.containsKey('exchangeRevision'), isFalse);

      final preserved = todayShifts[1] as Map;
      expect(preserved['assignedTo'], 'Aurora');
      expect(preserved['assignedToUid'], 'a');
      expect(preserved['isCompleted'], isTrue);
      expect(preserved['exchangeRevision'], 'revision-1');

      final reassignedFuture = tomorrowShifts.single as Map;
      expect(reassignedFuture['assignedTo'], 'Bianca');
      expect(reassignedFuture['assignedToUid'], 'b');
    });

    test('keeps roommate name when another member has the same name', () async {
      await firestore.collection('groups').doc('group-1').set({
        'memberUids': ['a', 'b'],
        'memberNames': {'a': 'Aurora', 'b': ' Aurora '},
        'roommates': ['Aurora'],
        'calendarSchedule': {},
      });

      await service.removeMemberFromGroup(
        groupId: 'group-1',
        uid: 'a',
        displayName: 'Aurora',
      );

      final data = (await firestore.collection('groups').doc('group-1').get())
          .data()!;

      expect(data['memberUids'], ['b']);
      expect(data['roommates'], ['Aurora']);
    });

    test('does nothing when the group does not exist', () async {
      await service.removeMemberFromGroup(
        groupId: 'missing-group',
        uid: 'a',
        displayName: 'Aurora',
      );

      expect((await firestore.collection('groups').get()).docs, isEmpty);
    });
  });
}
