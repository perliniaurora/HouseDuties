import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/cleaning_task.dart';
import 'package:house_duties/utils/cleaning_task_changes.dart';

void main() {
  const sink = CleaningTask(name: 'Sink');
  const shower = CleaningTask(name: 'Shower');
  const floor = CleaningTask(name: 'Floor');

  test('Concurrent appends preserve both additions', () {
    final result = CleaningTaskChanges.apply(
      current: [sink, shower],
      expected: [sink],
      proposed: [sink, floor],
      append: true,
    );
    expect(result.map((task) => task.name), ['Sink', 'Shower', 'Floor']);
  });

  test('Stale edit and deletion cannot overwrite a concurrent change', () {
    for (final proposed in <List<CleaningTask>>[
      [sink.copyWith(name: 'Tap')],
      [],
    ]) {
      expect(
        () => CleaningTaskChanges.apply(
          current: [sink.copyWith(isCompleted: true)],
          expected: [sink],
          proposed: proposed,
        ),
        throwsStateError,
      );
    }
  });

  test('An addition cannot resurrect a room', () {
    expect(
      () => CleaningTaskChanges.apply(
        current: null,
        expected: [],
        proposed: [sink],
        append: true,
      ),
      throwsStateError,
    );
  });

  test('Rejects an invalid room map instead of treating it as empty', () {
    expect(
      () => CleaningTaskChanges.decodeRooms({'Bathroom': false}),
      throwsStateError,
    );
  });

  test('Existing historical room is kept; new shifts need existing rooms', () {
    const historical = CleaningShift(
      room: 'Old room',
      assignedTo: 'Bianca',
      isCompleted: true,
    );
    const newShift = CleaningShift(room: 'Kitchen', assignedTo: 'Aurora');
    void validate(List<CleaningShift> next) =>
        CleaningTaskChanges.validateShiftRooms(
          rooms: {'Kitchen'},
          previous: [historical],
          next: next,
        );
    expect(() => validate([historical, newShift]), returnsNormally);
    expect(() => validate([newShift]), returnsNormally);
    expect(() => validate([historical, historical]), throwsStateError);
    expect(
      () => validate([historical.copyWith(isCompleted: false)]),
      throwsStateError,
    );
  });
}
