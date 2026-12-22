import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shift_exchange.dart';
import 'package:house_duties/utils/absence_shift_adjustment.dart';
import 'package:house_duties/utils/shift_exchange_logic.dart';

const aurora = GroupMember(uid: 'a', name: 'Aurora');
const bianca = GroupMember(uid: 'b', name: 'Bianca');
const ella = GroupMember(uid: 'e', name: 'Ella');
const manualMember = GroupMember(uid: 'local_1', name: 'Manual member');
const day = '2026-12-22';

CleaningShift shift(String room, GroupMember member, {bool done = false}) {
  return CleaningShift(
    room: room,
    task: 'Clean $room',
    assignedTo: member.displayName,
    assignedToUid: member.uid,
    isCompleted: done,
    exchangeRevision: 'example-revision',
  );
}

Map<String, List<CleaningShift>> adjust(
  Map<String, List<CleaningShift>> schedule, {
  Map<String, Set<String>> absences = const {
    day: {'a'},
  },
  Iterable<String> dates = const [day],
  List<GroupMember> members = const [aurora, bianca, ella, manualMember],
  Set<String> registered = const {'a', 'b', 'e'},
  bool fillUnassigned = false,
}) => AbsenceShiftAdjustment.adjust(
  schedule: schedule,
  affectedDates: dates,
  today: DateTime(2026, 12, 21),
  members: members,
  registeredUids: registered,
  absences: absences,
  fillUnassigned: fillUnassigned,
);

void main() {
  test('Single-member household on vacation clears the assignment', () {
    final changes = adjust(
      {
        day: [shift('Living Room', bianca)],
      },
      members: [bianca],
      registered: {'b'},
      absences: {
        day: {'b'},
      },
    );
    expect(changes[day]!.single.isUnassigned, isTrue);
    expect(changes[day]!.single.isCompleted, isFalse);
    expect(changes[day]!.single.task, 'Clean Living Room');
  });

  test('Repair across all absence dates is idempotent', () {
    final absences = <String, Set<String>>{
      day: {'a', 'b', 'e'},
      '2026-12-23': {'a'},
    };
    final schedule = {
      day: [shift('Kitchen', aurora)],
      '2026-12-23': [shift('Bathroom', aurora)],
    };
    final repaired = adjust(schedule, absences: absences, dates: absences.keys);
    expect(repaired[day]!.single.isUnassigned, isTrue);
    expect(repaired['2026-12-23']!.single.assignedToUid, isNot('a'));
    expect(
      adjust(
        {...schedule, ...repaired},
        absences: absences,
        dates: absences.keys,
      ),
      isEmpty,
    );
  });

  test('Reassign only unfinished shifts on affected future dates', () {
    final original = shift('Kitchen', aurora);
    final done = shift('Bathroom', aurora, done: true);
    final other = shift('Living Room', bianca);
    final past = shift('Balcony', aurora);
    final nextDay = shift('Storage', aurora);
    final schedule = {
      day: [original, done, other],
      '2026-12-20': [past],
      '2026-12-23': [nextDay],
    };

    final changes = adjust(
      schedule,
      dates: [day, '2026-12-20'],
      absences: {
        day: {'a'},
        '2026-12-20': {'a'},
      },
    );

    expect(changes.keys, [day]);
    final result = changes[day]!;
    expect(result.length, 3);
    expect(result.first.assignedToUid, 'e');
    expect(result.first.room, original.room);
    expect(result.first.task, original.task);
    expect(result.first.exchangeRevision, isEmpty);
    expect(identical(result[1], done), isTrue);
    expect(identical(result[2], other), isTrue);
    expect(schedule[day]!.first.assignedToUid, 'a');
  });

  test(
    'Each reassignment updates workloads and uses only available members',
    () {
      final changes = adjust({
        day: [shift('Kitchen', aurora), shift('Bathroom', aurora)],
      });
      final owners = changes[day]!.map((shift) => shift.assignedToUid).toSet();
      expect(owners, {'b', 'e'});
    },
  );

  test('Workload of the entire week influences reassignment', () {
    final changes = adjust({
      day: [shift('Kitchen', aurora)],
      '2026-12-24': [shift('Bathroom', bianca), shift('Balcony', bianca)],
    });
    expect(changes[day]!.single.assignedToUid, 'e');
  });

  test('With nobody available, keep the shift explicitly unassigned', () {
    final original = shift('Kitchen', aurora);
    final changes = adjust(
      {
        day: [original],
      },
      absences: {
        day: {'a', 'b', 'e'},
      },
    );
    final unassigned = changes[day]!.single;
    expect(unassigned.isUnassigned, isTrue);
    expect(unassigned.assigneeLabel, 'Unassigned');
    expect(unassigned.assignedToUid, isEmpty);
    expect(unassigned.assignedTo, isEmpty);
    expect(unassigned.room, original.room);
    expect(unassigned.task, original.task);
    expect(unassigned.exchangeRevision, isEmpty);
    expect(CleaningShift.fromJson(unassigned.toJson()).isUnassigned, isTrue);
  });

  test(
    'Removing an absence fills unassigned shifts, not valid assignments',
    () {
      final unassigned = const CleaningShift(room: 'Kitchen', assignedTo: '');
      final existing = shift('Bathroom', bianca);
      final changes = adjust(
        {
          day: [unassigned, existing],
        },
        absences: {
          day: {'e'},
        },
        fillUnassigned: true,
      );
      expect(changes[day]!.first.assignedToUid, 'a');
      expect(identical(changes[day]![1], existing), isTrue);
    },
  );

  test('Unambiguous old name-only assignments are adjusted', () {
    const old = CleaningShift(room: 'Kitchen', assignedTo: 'Aurora');
    final changes = adjust({
      day: [old],
    });
    expect(changes[day]!.single.assignedToUid, 'b');
  });

  test('Do not guess an ambiguous name-only assignment', () {
    const old = CleaningShift(room: 'Kitchen', assignedTo: 'Aurora');
    final changes = adjust(
      {
        day: [old],
      },
      members: [
        aurora,
        bianca,
        const GroupMember(uid: 'second', name: 'Aurora'),
      ],
      registered: {'a', 'b', 'second'},
    );
    expect(changes, isEmpty);
  });

  test('Today is included, invalid dates and duplicate dates are safe', () {
    final changes = adjust(
      {
        '2026-12-21': [shift('Kitchen', aurora)],
      },
      dates: ['2026-12-21', 'invalid', '2026-12-21'],
      absences: {
        '2026-12-21': {'a', 'b'},
      },
    );
    expect(changes.keys, ['2026-12-21']);
    expect(changes.values.single.single.assignedToUid, 'e');
  });

  test('A new manual assignment to an absent person is rejected', () {
    expect(
      () => AbsenceShiftAdjustment.validateDayChange(
        previous: [],
        next: [shift('Kitchen', aurora)],
        absent: {'a'},
        members: [aurora, bianca],
      ),
      throwsA(isA<AbsentShiftAssignmentException>()),
    );
  });

  test('An existing incompatible shift does not block unrelated changes', () {
    final old = shift('Kitchen', aurora);
    expect(
      () => AbsenceShiftAdjustment.validateDayChange(
        previous: [old],
        next: [old, shift('Bathroom', bianca)],
        absent: {'a'},
        members: [aurora, bianca],
      ),
      returnsNormally,
    );
    expect(
      () => AbsenceShiftAdjustment.validateDayChange(
        previous: [old],
        next: [old, old],
        absent: {'a'},
        members: [aurora, bianca],
      ),
      throwsA(isA<AbsentShiftAssignmentException>()),
    );
  });

  test('Completing an old conflicting shift is possible, reopening is not', () {
    final open = shift('Kitchen', aurora);
    final done = open.copyWith(isCompleted: true);
    expect(
      () => AbsenceShiftAdjustment.validateDayChange(
        previous: [open],
        next: [done],
        absent: {'a'},
        members: [aurora],
      ),
      returnsNormally,
    );
    expect(
      () => AbsenceShiftAdjustment.validateDayChange(
        previous: [done],
        next: [open],
        absent: {'a'},
        members: [aurora],
      ),
      throwsA(isA<AbsentShiftAssignmentException>()),
    );
  });

  test('Reassignment invalidates requests tied to an old shift revision', () {
    final original = shift('Kitchen', aurora);
    final saved = ExchangeSlot(day: day, index: 0, shift: original);
    final changes = adjust({
      day: [original],
    });

    expect(
      () => ShiftExchangeLogic.resolve(changes, saved),
      throwsA(isA<ShiftExchangeException>()),
    );
  });
}
