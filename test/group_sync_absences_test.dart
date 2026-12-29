import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/services/sync_service.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;
  late GroupSyncService service;

  const day = '2099-12-28';
  const nextDay = '2099-12-29';

  final originalShift = const CleaningShift(
    room: 'Kitchen',
    task: 'Clean kitchen',
    assignedTo: 'Aurora',
    assignedToUid: 'user-1',
    exchangeRevision: 'revision-1',
  );

  final completedShift = const CleaningShift(
    room: 'Bathroom',
    task: 'Clean bathroom',
    assignedTo: 'Aurora',
    assignedToUid: 'user-1',
    isCompleted: true,
  );

  setUp(() {
    firestore = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(mockUser: MockUser(uid: 'user-1'), signedIn: true);
    service = GroupSyncService(db: firestore, auth: auth);
  });

  Future<void> createGroup({
    List<String> members = const ['user-1', 'user-2'],
    Map<String, dynamic>? calendar,
    Map<String, dynamic>? absences,
  }) async {
    await firestore.collection('groups').doc('group-1').set({
      'memberUids': members,
      'memberNames': {'user-1': 'Aurora', 'user-2': 'Bianca'},
      'roommates': [],
      'calendarSchedule':
          calendar ??
          {
            day: [originalShift.toJson(), completedShift.toJson()],
            nextDay: [originalShift.toJson()],
          },
      'absences': absences ?? <String, dynamic>{},
    });
  }

  group('GroupSyncService - absences', () {
    test('registers an absence and adjusts future shifts', () async {
      await createGroup();

      await service.setAbsenceRange(
        groupId: 'group-1',
        uid: 'user-1',
        dateKeys: [day],
      );

      final document = await firestore
          .collection('groups')
          .doc('group-1')
          .get();
      final data = document.data()!;

      expect((data['absences'] as Map)[day], ['user-1']);

      final shifts = (data['calendarSchedule'] as Map)[day] as List;
      final reassigned = CleaningShift.fromJson(
        Map<String, dynamic>.from(shifts.first as Map),
      );
      final completed = CleaningShift.fromJson(
        Map<String, dynamic>.from(shifts[1] as Map),
      );

      expect(reassigned.assignedToUid, isNot('user-1'));
      expect(reassigned.exchangeRevision, isEmpty);
      expect(completed.assignedToUid, 'user-1');
      expect(completed.isCompleted, isTrue);
    });

    test('registers multiple absence dates', () async {
      await createGroup();

      await service.setAbsenceRange(
        groupId: 'group-1',
        uid: 'user-1',
        dateKeys: [day, nextDay],
      );

      final document = await firestore
          .collection('groups')
          .doc('group-1')
          .get();
      final absences = document.data()!['absences'] as Map;

      expect(absences[day], ['user-1']);
      expect(absences[nextDay], ['user-1']);
    });

    test('does not duplicate an existing absence', () async {
      await createGroup(
        absences: {
          day: ['user-1'],
        },
      );

      await service.setAbsenceRange(
        groupId: 'group-1',
        uid: 'user-1',
        dateKeys: [day],
      );

      final activity = await firestore
          .collection('groups')
          .doc('group-1')
          .collection('houseActivity')
          .get();

      expect(activity.docs, isEmpty);
    });

    test('removes an absence and updates the absence map', () async {
      await createGroup(
        absences: {
          day: ['user-1', 'user-2'],
        },
      );

      await service.removeAbsenceDate(
        groupId: 'group-1',
        uid: 'user-1',
        dateKey: day,
      );

      final document = await firestore
          .collection('groups')
          .doc('group-1')
          .get();
      final absences = document.data()!['absences'] as Map;

      expect(absences[day], ['user-2']);
    });

    test('handles removing the last absence without throwing', () async {
      await createGroup(
        absences: {
          day: ['user-1'],
        },
      );

      await expectLater(
        service.removeAbsenceDate(
          groupId: 'group-1',
          uid: 'user-1',
          dateKey: day,
        ),
        completes,
      );
    });

    test('rejects absence for a non-registered member', () async {
      await createGroup(members: ['user-1']);

      await expectLater(
        service.setAbsenceRange(
          groupId: 'group-1',
          uid: 'legacy-member',
          dateKeys: [day],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('rejects absence when group does not exist', () async {
      await expectLater(
        service.setAbsenceRange(
          groupId: 'missing-group',
          uid: 'user-1',
          dateKeys: [day],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('ignores empty parameters', () async {
      await createGroup();

      await service.setAbsenceRange(
        groupId: '',
        uid: 'user-1',
        dateKeys: [day],
      );

      await service.setAbsenceRange(
        groupId: 'group-1',
        uid: '',
        dateKeys: [day],
      );

      await service.setAbsenceRange(
        groupId: 'group-1',
        uid: 'user-1',
        dateKeys: [],
      );

      final document = await firestore
          .collection('groups')
          .doc('group-1')
          .get();

      expect(document.data()!['absences'], isEmpty);
    });

    test('watchAbsences emits the current absence map', () async {
      await createGroup(
        absences: {
          day: ['user-1'],
        },
      );

      final result = await service.watchAbsences('group-1').first;

      expect(result[day], {'user-1'});
    });

    test('fetchAbsencesOnce returns the current absence map', () async {
      await createGroup(
        absences: {
          day: ['user-1', 'user-2'],
        },
      );

      final result = await service.fetchAbsencesOnce('group-1');

      expect(result[day], {'user-1', 'user-2'});
    });

    test('empty group ID returns an empty absence map', () async {
      expect(await service.fetchAbsencesOnce(''), isEmpty);
      expect(await service.watchAbsences('').first, isEmpty);
    });
  });
}
