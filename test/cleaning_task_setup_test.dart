import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/utils/cleaning_task_changes.dart';
import 'package:house_duties/utils/cleaning_task_setup.dart';

void main() {
  test('Import creates the original 15 suggested tasks in four rooms', () {
    final original = <String, dynamic>{};
    final result = CleaningTaskSetup.importSuggested(original);
    expect(original, isEmpty);
    expect(result.addedCount, 15);
    expect(
      result.rooms.keys,
      unorderedEquals(['Kitchen', 'Bathroom', 'Living Room', 'Balcony']),
    );
    final decoded = CleaningTaskChanges.decodeRooms(result.rooms);
    expect(decoded.values.expand((tasks) => tasks).length, 15);
    expect(
      decoded.values
          .expand((tasks) => tasks)
          .every((task) => !task.isCompleted),
      isTrue,
    );
    final second = CleaningTaskSetup.importSuggested(result.rooms);
    expect(second.addedCount, 0);
    expect(second.rooms, result.rooms);
  });

  test(
    'Import preserves existing task records and does not duplicate names',
    () {
      final task = {
        'name': ' Sweep   and mop the floor ',
        'isCompleted': true,
        'extra': 'preserve me',
      };
      final original = <String, dynamic>{
        ' kitchen ': [task],
        'Bedroom': [
          {'name': 'Make the bed', 'isCompleted': true},
        ],
        'Bathroom': [],
      };
      final result = CleaningTaskSetup.importSuggested(original);
      expect(result.addedCount, 14);
      expect(result.rooms.containsKey('Kitchen'), isFalse);
      expect(result.rooms[' kitchen '].first, task);
      expect(result.rooms[' kitchen '].length, 5);
      expect(result.rooms['Bedroom'], original['Bedroom']);
      expect(original[' kitchen '].length, 1);
      expect(original['Bathroom'], isEmpty);
    },
  );

  test('Custom creation adds the room and its first task together', () {
    final original = <String, dynamic>{};
    final result = CleaningTaskSetup.createCustom(
      original,
      roomName: ' Bedroom ',
      taskName: ' Make the bed ',
      createRoom: true,
    );
    expect(result.addedCount, 1);
    expect(original, isEmpty);
    final tasks = CleaningTaskChanges.decodeRooms(result.rooms)['Bedroom']!;
    expect(tasks.single.name, 'Make the bed');
    expect(tasks.single.isCompleted, isFalse);
    final appended = CleaningTaskSetup.createCustom(
      result.rooms,
      roomName: 'Bedroom',
      taskName: 'Dust the shelf',
      createRoom: false,
    );
    expect(appended.addedCount, 1);
    expect(appended.rooms['Bedroom'].length, 2);
    expect(result.rooms['Bedroom'].length, 1);
    final duplicate = CleaningTaskSetup.createCustom(
      appended.rooms,
      roomName: 'Bedroom',
      taskName: 'make  THE bed',
      createRoom: false,
    );
    expect(duplicate.addedCount, 0);
    expect(duplicate.rooms, appended.rooms);
    expect(
      () => CleaningTaskSetup.createCustom(
        result.rooms,
        roomName: 'bedroom',
        taskName: 'New task',
        createRoom: true,
      ),
      throwsStateError,
    );
  });

  test('Invalid inputs or stale room selection never create a room', () {
    for (final name in ['', '   ']) {
      expect(
        () => CleaningTaskSetup.createCustom(
          {},
          roomName: name,
          taskName: 'Task',
          createRoom: true,
        ),
        throwsStateError,
      );
      expect(
        () => CleaningTaskSetup.createCustom(
          {},
          roomName: 'Room',
          taskName: name,
          createRoom: true,
        ),
        throwsStateError,
      );
    }
    expect(
      () => CleaningTaskSetup.createCustom(
        {},
        roomName: 'Deleted room',
        taskName: 'Task',
        createRoom: false,
      ),
      throwsStateError,
    );
    expect(() => CleaningTaskSetup.importSuggested(null), throwsStateError);
    expect(
      () => CleaningTaskSetup.importSuggested({
        'Kitchen': [42],
      }),
      throwsStateError,
    );
    expect(
      () => CleaningTaskSetup.importSuggested({'Kitchen': [], ' kitchen ': []}),
      throwsStateError,
    );
  });
}
