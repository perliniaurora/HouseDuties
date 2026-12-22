import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/utils/shift_generator.dart';

const members = [
  GroupMember(uid: 'a', name: 'Aurora'),
  GroupMember(uid: 'b', name: 'Bianca'),
];

ShiftGenerationResult generate({
  required DateTime selected,
  required int target,
  ShiftGenerationScope scope = ShiftGenerationScope.week,
  Set<String> holidays = const {},
  Map<String, Set<String>> absences = const {},
  Map<String, List<CleaningShift>> existing = const {},
}) {
  return ShiftGenerator.generateAdditions(
    selectedDate: selected,
    today: DateTime(2026, 12, 21),
    members: members,
    existingSchedule: existing,
    absencesByDate: absences,
    config: ShiftGenerationConfig(
      scope: scope,
      repetitionsByRoom: {'Kitchen': target},
      avoidItalianHolidays: holidays.isNotEmpty,
    ),
    excludedDates: holidays,
  );
}

void main() {
  test('holiday avoidance cannot silently run without holiday data', () {
    expect(
      () => ShiftGenerator.generateAdditions(
        selectedDate: DateTime(2026, 12, 21),
        today: DateTime(2026, 12, 21),
        members: members,
        existingSchedule: const {},
        absencesByDate: const {},
        config: const ShiftGenerationConfig(
          scope: ShiftGenerationScope.week,
          repetitionsByRoom: {'Kitchen': 1},
          avoidItalianHolidays: true,
        ),
      ),
      throwsStateError,
    );
  });

  test('weekly generation skips holidays but still fills possible dates', () {
    final result = generate(
      selected: DateTime(2026, 12, 21),
      target: 7,
      holidays: {'2026-12-25', '2026-12-26'},
      absences: {
        '2026-12-24': {'a', 'b'},
      },
    );
    expect(result.addedCount, 4);
    expect(result.additions.keys, isNot(contains('2026-12-25')));
    expect(result.additions.keys, isNot(contains('2026-12-26')));
    expect(result.additions.keys, isNot(contains('2026-12-24')));
    expect(result.missingByRoom, {'Kitchen': 3});
  });

  test(
    'existing holiday shifts count towards the target and are untouched',
    () {
      const old = CleaningShift(
        room: 'Kitchen',
        assignedTo: 'Aurora',
        assignedToUid: 'a',
      );
      final existing = {
        '2026-12-25': [old],
      };
      final result = generate(
        selected: DateTime(2026, 12, 21),
        target: 3,
        holidays: {'2026-12-25', '2026-12-26'},
        existing: existing,
      );
      expect(result.addedCount, 2);
      expect(result.additions.containsKey('2026-12-25'), isFalse);
      expect(existing.values.single.single, same(old));
      expect(result.missingByRoom, isEmpty);
    },
  );

  test('without exclusion all seven dates remain possible', () {
    final result = generate(selected: DateTime(2026, 12, 21), target: 7);
    expect(result.addedCount, 7);
    expect(result.additions.containsKey('2026-12-25'), isTrue);
  });

  test('week crossing new year and monthly generation respect exclusions', () {
    final crossYear = generate(
      selected: DateTime(2026, 12, 29),
      target: 7,
      holidays: {'2027-01-01'},
    );
    expect(crossYear.addedCount, 6);
    expect(crossYear.additions.containsKey('2027-01-01'), isFalse);

    final month = generate(
      selected: DateTime(2027, 1, 1),
      scope: ShiftGenerationScope.month,
      target: 31,
      holidays: {'2027-01-01', '2027-01-06'},
    );
    expect(month.addedCount, 29);
    expect(month.missingByRoom, {'Kitchen': 2});
  });
}
