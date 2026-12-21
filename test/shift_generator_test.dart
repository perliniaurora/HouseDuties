import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/utils/shift_generator.dart';

const aurora = GroupMember(uid: 'a', name: 'Aurora');
const bianca = GroupMember(uid: 'b', name: 'Bianca');

CleaningShift shift(String room, GroupMember member, {bool done = false}) {
  return CleaningShift(
    room: room,
    assignedTo: member.name,
    assignedToUid: member.uid,
    isCompleted: done,
  );
}

ShiftGenerationResult generate({
  Map<String, int> frequencies = const {'Bathroom': 1},
  Map<String, List<CleaningShift>> existing = const {},
  Map<String, Set<String>> absences = const {},
  List<GroupMember> members = const [aurora, bianca],
  DateTime? day,
  DateTime? today,
  ShiftGenerationScope scope = ShiftGenerationScope.week,
}) {
  return ShiftGenerator.generateAdditions(
    selectedDate: day ?? DateTime(2026, 12, 21),
    today: today ?? DateTime(2026, 12, 21),
    members: members,
    existingSchedule: existing,
    absencesByDate: absences,
    config: ShiftGenerationConfig(scope: scope, repetitionsByRoom: frequencies),
  );
}

Map<String, List<CleaningShift>> merge(
  Map<String, List<CleaningShift>> existing,
  ShiftGenerationResult result,
) => {
  ...existing,
  for (final entry in result.additions.entries)
    entry.key: [...?existing[entry.key], ...entry.value],
};

void main() {
  test('weekly targets apply to each room, not each day', () {
    final result = generate(
      frequencies: {
        'Bathroom': 2,
        'Kitchen': 1,
        'Living Room': 1,
        'Balcony': 0,
      },
    );
    final rooms = result.additions.values
        .expand((shifts) => shifts)
        .map((s) => s.room);
    expect(result.addedCount, 4);
    expect(rooms.where((r) => r == 'Bathroom').length, 2);
    expect(rooms.where((r) => r == 'Kitchen').length, 1);
    expect(rooms.where((r) => r == 'Living Room').length, 1);
    expect(rooms.contains('Balcony'), isFalse);
    expect(result.missingByRoom, isEmpty);
  });

  test('a completed visit earlier in the period reduces the target', () {
    final existing = {
      '2026-12-21': [shift('Bathroom', aurora, done: true)],
      '2026-12-23': [shift('Kitchen', bianca)],
    };
    final result = generate(
      today: DateTime(2026, 12, 23),
      frequencies: {'Bathroom': 1, 'Kitchen': 2},
      existing: existing,
    );
    expect(result.addedCount, 1);
    expect(result.additions.values.single.single.room, 'Kitchen');
    expect(existing['2026-12-21']!.single.isCompleted, isTrue);
    expect(existing['2026-12-23']!.length, 1);
    expect(
      result.additions.keys.every((k) => k.compareTo('2026-12-23') >= 0),
      isTrue,
    );
  });

  test('regenerating after saving existing shifts is idempotent', () {
    final frequencies = {'Bathroom': 3, 'Kitchen': 2};
    final result = generate(frequencies: frequencies);
    final second = generate(
      frequencies: frequencies,
      existing: merge({}, result),
    );
    expect(second.addedCount, 0);
    expect(second.missingByRoom, isEmpty);
  });

  test('the roommate who cleaned the bathroom last week rotates', () {
    final result = generate(
      existing: {
        '2026-12-16': [shift('Bathroom', aurora, done: true)],
      },
    );
    expect(result.additions.values.single.single.assignedToUid, bianca.uid);
  });

  test('historical completed workload influences the assignment', () {
    final result = generate(
      existing: {
        '2026-12-15': [
          shift('Kitchen', aurora, done: true),
          shift('Living Room', aurora, done: true),
          shift('Balcony', aurora, done: true),
        ],
        '2026-12-16': [shift('Bathroom', bianca, done: false)],
      },
    );
    expect(result.additions.values.single.single.assignedToUid, bianca.uid);
  });

  test('advance planning rotates rooms against the previous planned week', () {
    final result = generate(
      day: DateTime(2026, 12, 28),
      existing: {
        '2026-12-24': [shift('Bathroom', aurora)],
      },
    );
    expect(result.additions.values.single.single.assignedToUid, bianca.uid);
  });

  test('a legacy assignment is recognized using an unambiguous name', () {
    final result = generate(
      existing: {
        '2026-12-16': [
          const CleaningShift(
            room: 'Bathroom',
            assignedTo: 'Aurora',
            isCompleted: true,
          ),
        ],
      },
    );
    expect(result.additions.values.single.single.assignedToUid, bianca.uid);
  });

  test('absences are respected even if preferred roommate is unavailable', () {
    final result = generate(
      existing: {
        '2026-12-16': [shift('Bathroom', aurora, done: true)],
      },
      absences: {
        for (var day = 21; day <= 27; day++) '2026-12-$day': {'b'},
      },
    );
    expect(result.additions.values.single.single.assignedToUid, aurora.uid);
  });

  test('unschedulable targets are reported, not duplicated on one date', () {
    final result = generate(
      frequencies: {'Bathroom': 3},
      absences: {
        for (var day = 21; day <= 26; day++) '2026-12-$day': {'a', 'b'},
      },
    );
    expect(result.addedCount, 1);
    expect(result.additions.keys.single, '2026-12-27');
    expect(result.missingByRoom, {'Bathroom': 2});
  });

  test('a selected future month covers only its actual dates', () {
    final result = generate(
      day: DateTime(2027, 2, 15),
      scope: ShiftGenerationScope.month,
      frequencies: {'Bathroom': 4},
    );
    expect(result.addedCount, 4);
    expect(
      result.additions.keys.every((k) => k.startsWith('2027-02-')),
      isTrue,
    );
    expect(result.additions.length, 4);
  });

  test('monthly frequencies include visits earlier in the selected month', () {
    final result = generate(
      scope: ShiftGenerationScope.month,
      frequencies: {'Bathroom': 2},
      existing: {
        '2026-12-04': [shift('Bathroom', aurora, done: true)],
        '2026-12-18': [shift('Bathroom', bianca, done: true)],
      },
    );
    expect(result.addedCount, 0);
    expect(result.missingByRoom, isEmpty);
  });

  test('no shifts are generated in a past period', () {
    final result = generate(day: DateTime(2026, 12, 14));
    expect(result.addedCount, 0);
    expect(result.missingByRoom, {'Bathroom': 1});
  });

  test('a legacy name-only member is never automatically assigned', () {
    final result = generate(
      members: [const GroupMember(uid: 'legacy_Name', name: 'Name')],
    );
    expect(result.addedCount, 0);
    expect(result.missingByRoom, {'Bathroom': 1});
  });

  test('repeated room visits are spaced across the week', () {
    final result = generate(frequencies: {'Bathroom': 3});
    final days = result.additions.keys.toList()..sort();
    expect(days.length, 3);
    for (var i = 1; i < days.length; i++) {
      final gap = DateTime.parse('${days[i]}T00:00:00Z')
          .difference(DateTime.parse('${days[i - 1]}T00:00:00Z'))
          .inDays;
      expect(gap >= 2, isTrue);
    }
  });

  test('multiple legacy tasks for one room on a date count as one visit', () {
    final result = generate(
      frequencies: {'Bathroom': 2},
      existing: {
        '2026-12-21': [
          shift('Bathroom', aurora, done: true),
          shift('Bathroom', aurora, done: true),
        ],
      },
    );
    expect(result.addedCount, 1);
  });

  test('all rooms rotate on the following week with equal completed loads', () {
    const frequencies = {
      'Bathroom': 1,
      'Kitchen': 1,
      'Living Room': 1,
      'Balcony': 1,
    };
    final first = generate(frequencies: frequencies);
    final completed = {
      for (final entry in first.additions.entries)
        entry.key: [for (final s in entry.value) s.copyWith(isCompleted: true)],
    };
    final next = generate(
      frequencies: frequencies,
      day: DateTime(2026, 12, 28),
      today: DateTime(2026, 12, 28),
      existing: completed,
    );
    final previous = {
      for (final s in first.additions.values.expand((s) => s))
        s.room: s.assignedToUid,
    };
    expect(next.addedCount, 4);
    for (final s in next.additions.values.expand((s) => s)) {
      expect(s.assignedToUid != previous[s.room], isTrue);
    }
  });

  test('with equal history, total load is balanced across roommates', () {
    final result = generate(
      frequencies: {
        'Bathroom': 1,
        'Kitchen': 1,
        'Living Room': 1,
        'Balcony': 1,
      },
    );
    final shifts = result.additions.values.expand((s) => s);
    expect(shifts.where((s) => s.assignedToUid == aurora.uid).length, 2);
    expect(shifts.where((s) => s.assignedToUid == bianca.uid).length, 2);
  });
}
