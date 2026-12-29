import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/app/app_theme.dart';
import 'package:house_duties/models/cleaning_task.dart';
import 'package:house_duties/models/group_data.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/cleaning_tasks_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/screens/cleaning/cleaning_tasks_page.dart';

Future<void> _settleWidgetTest(WidgetTester tester) async {
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 5),
  );
}

StreamController<RoomTasksMap> _testUpdates() {
  final updates = StreamController<RoomTasksMap>.broadcast(sync: true);
  addTearDown(() {
    if (!updates.isClosed) unawaited(updates.close());
  });
  return updates;
}

Future<void> _disposeFixture(
  WidgetTester tester,
  StreamController<RoomTasksMap> updates,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  if (!updates.isClosed) unawaited(updates.close());
  await tester.pump();
}

const _group = HomeGroup(id: 'test-group', name: 'New home', location: 'Parma');

class _TestGroups extends HomeGroupsNotifier {
  @override
  HomeGroupsState build() =>
      const HomeGroupsState(groups: [_group], activeGroup: _group);
}

class _NoActiveTestGroups extends HomeGroupsNotifier {
  @override
  HomeGroupsState build() =>
      const HomeGroupsState(groups: [_group], activeGroup: null);
}

class _TestTasks extends CleaningTasksNotifier {
  final StreamController<RoomTasksMap> updates;

  _TestTasks(this.updates);

  RoomTasksMap currentRooms = {};

  int imports = 0;
  int roomAdds = 0;
  int taskAdds = 0;
  int taskRenames = 0;
  int taskDeletes = 0;
  int roomRenames = 0;
  int roomDeletes = 0;

  Object? addRoomError;
  Object? addTaskError;

  bool addRoomResult = true;
  bool renameTaskResult = true;
  bool renameRoomResult = true;
  bool deleteRoomResult = true;

  ({String room, String task, bool createRoom})? custom;

  void _emit(RoomTasksMap rooms) {
    currentRooms = {
      for (final entry in rooms.entries)
        entry.key: List<CleaningTask>.from(entry.value),
    };
    updates.add(currentRooms);
  }

  @override
  GroupTasksMap build() => {};

  @override
  Future<int> importSuggestedTasks(HomeGroup group) async {
    expect(group.id, _group.id);
    imports++;
    _emit(initialCleaningTasks());
    return 15;
  }

  @override
  Future<int> createCustomTask(
    HomeGroup group, {
    required String roomName,
    required String taskName,
    required bool createRoom,
  }) async {
    expect(group.id, _group.id);
    custom = (room: roomName, task: taskName, createRoom: createRoom);
    _emit({
      ...currentRooms,
      roomName: [
        ...(currentRooms[roomName] ?? []),
        CleaningTask(name: taskName),
      ],
    });
    return 1;
  }

  @override
  Future<bool> addRoom(HomeGroup group, String roomName) async {
    roomAdds++;

    if (addRoomError case final error?) throw error;
    if (!addRoomResult || currentRooms.containsKey(roomName)) return false;

    _emit({...currentRooms, roomName: []});
    return true;
  }

  @override
  Future<void> addTask(
    HomeGroup group,
    String roomName,
    String taskName, {
    List<CleaningTask>? expectedTasks,
  }) async {
    taskAdds++;

    if (addTaskError case final error?) throw error;

    _emit({
      ...currentRooms,
      roomName: [
        ...(currentRooms[roomName] ?? []),
        CleaningTask(name: taskName.trim()),
      ],
    });
  }

  @override
  Future<bool> renameTask(
    HomeGroup group,
    String roomName,
    int taskIndex,
    String oldName,
    String newName, {
    List<CleaningTask>? expectedTasks,
  }) async {
    taskRenames++;
    if (!renameTaskResult) return false;
    final tasks = List<CleaningTask>.from(currentRooms[roomName]!);
    tasks[taskIndex] = tasks[taskIndex].copyWith(name: newName.trim());

    _emit({...currentRooms, roomName: tasks});
    return true;
  }

  @override
  Future<void> deleteTask(
    HomeGroup group,
    String roomName,
    int taskIndex, {
    List<CleaningTask>? expectedTasks,
  }) async {
    taskDeletes++;
    final tasks = List<CleaningTask>.from(currentRooms[roomName]!);
    tasks.removeAt(taskIndex);

    _emit({...currentRooms, roomName: tasks});
  }

  @override
  Future<bool> renameRoom(
    HomeGroup group,
    String oldRoomName,
    String newRoomName, {
    List<CleaningTask>? expectedTasks,
  }) async {
    roomRenames++;
    if (!renameRoomResult) return false;
    final rooms = Map<String, List<CleaningTask>>.from(currentRooms);
    final tasks = rooms.remove(oldRoomName)!;
    rooms[newRoomName.trim()] = tasks;

    _emit(rooms);
    return true;
  }

  @override
  Future<bool> deleteRoom(
    HomeGroup group,
    String roomName, {
    List<CleaningTask>? expectedTasks,
  }) async {
    roomDeletes++;
    if (!deleteRoomResult) return false;
    final rooms = Map<String, List<CleaningTask>>.from(currentRooms);
    rooms.remove(roomName);

    _emit(rooms);
    return true;
  }
}

Future<void> _open(
  WidgetTester tester,
  ThemeMode mode,
  _TestTasks tasks,
  RoomTasksMap initial, {
  String? focusedRoom,
}) async {
  tasks.currentRooms = initial;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        homeGroupsProvider.overrideWith(_TestGroups.new),
        cleaningTasksProvider.overrideWith(() => tasks),
        cleaningTasksForGroupProvider(_group.id)
            .overrideWith((ref) => tasks.updates.stream),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: CleaningTasksPage(focusedRoom: focusedRoom),
      ),
    ),
  );
  await tester.pump();
  expect(
    tasks.updates.hasListener,
    isTrue,
    reason: 'The room stream must be subscribed before emitting test data.',
  );
  tasks.updates.add(initial);
  await _settleWidgetTest(tester);
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Empty tasks and import work in $mode', (tester) async {
      final updates = _testUpdates();
      final tasks = _TestTasks(updates);
      await _open(tester, mode, tasks, {});
      expect(find.text('No cleaning tasks yet'), findsOneWidget);
      expect(find.text('Add suggested tasks'), findsOneWidget);
      expect(find.text('Create custom task'), findsOneWidget);
      expect(find.byTooltip('Add room'), findsOneWidget);
      expect(find.text('Kitchen'), findsNothing);

      await tester.tap(find.text('Add suggested tasks'));
      await _settleWidgetTest(tester);
      expect(tasks.imports, 1);
      expect(find.text('No cleaning tasks yet'), findsNothing);
      expect(find.text('Kitchen'), findsOneWidget);
      expect(find.text('Tasks by room'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _disposeFixture(tester, updates);
    });
  }

  testWidgets('Create custom task in a new room', (tester) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates);
    await _open(tester, ThemeMode.light, tasks, {});
    await tester.tap(find.text('Create custom task'));
    await _settleWidgetTest(tester);
    expect(find.byType(TextFormField), findsNWidgets(2));
    await tester.enterText(find.byType(TextFormField).at(0), ' Bedroom ');
    await tester.enterText(find.byType(TextFormField).at(1), ' Make the bed ');
    final submit = find.widgetWithText(FilledButton, 'Add task');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await _settleWidgetTest(tester);
    expect(tasks.custom, (
      room: 'Bedroom',
      task: 'Make the bed',
      createRoom: true,
    ));
    expect(find.text('No cleaning tasks yet'), findsNothing);
    expect(find.text('Bedroom'), findsOneWidget);
    expect(find.text('Make the bed'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _disposeFixture(tester, updates);
  });

  testWidgets('An existing room can receive its first custom task', (
    tester,
  ) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates);
    await _open(tester, ThemeMode.dark, tasks, {'Bedroom': []});
    await tester.tap(find.text('Create custom task'));
    await _settleWidgetTest(tester);
    expect(find.byType(TextFormField), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Make the bed');
    final submit = find.widgetWithText(FilledButton, 'Add task');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await _settleWidgetTest(tester);
    expect(tasks.custom, (
      room: 'Bedroom',
      task: 'Make the bed',
      createRoom: false,
    ));
    expect(find.text('Make the bed'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _disposeFixture(tester, updates);
  });

  testWidgets('A populated group keeps the normal room list', (tester) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates);
    await _open(tester, ThemeMode.light, tasks, {
      'Bedroom': [const CleaningTask(name: 'Make the bed', isCompleted: true)],
    });
    expect(find.text('Bedroom'), findsOneWidget);
    expect(find.text('Make the bed'), findsOneWidget);
    expect(find.text('Add suggested tasks'), findsNothing);
    expect(find.text('No cleaning tasks yet'), findsNothing);
    expect(tester.takeException(), isNull);
    await _disposeFixture(tester, updates);
  });

  testWidgets('Adding a room and a task updates the room list', (tester) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates);

    await _open(tester, ThemeMode.light, tasks, {});

    await tester.tap(find.byTooltip('Add room'));
    await _settleWidgetTest(tester);

    await tester.enterText(find.byType(TextField), 'Bedroom');
    await tester.tap(find.text('Save Room'));
    await _settleWidgetTest(tester);

    expect(tasks.roomAdds, 1);
    expect(tasks.currentRooms, contains('Bedroom'));
    expect(find.text('Bedroom'), findsOneWidget);

    final addTaskButton = find.text('Add Task');
    await tester.ensureVisible(addTaskButton);
    await tester.pumpAndSettle();

    expect(addTaskButton, findsOneWidget);

    await tester.tap(addTaskButton);
    await tester.pumpAndSettle();

    expect(find.text('Task name'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Make the bed');
    await tester.tap(find.text('Add'));
    await _settleWidgetTest(tester);

    expect(tasks.taskAdds, 1);
    expect(tasks.currentRooms['Bedroom']!.single.name, 'Make the bed');
    expect(find.text('Make the bed'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _disposeFixture(tester, updates);
  });

  testWidgets('Tasks can be renamed and deleted from management panel', (
    tester,
  ) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates);

    await _open(tester, ThemeMode.light, tasks, {
      'Kitchen': [const CleaningTask(name: 'Wash dishes')],
    });

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await _settleWidgetTest(tester);
    await tester.tap(find.text('Manage tasks'));
    await _settleWidgetTest(tester);

    expect(find.text('Manage tasks - Kitchen'), findsOneWidget);
    expect(find.text('Wash dishes'), findsWidgets);

    await tester.tap(find.byTooltip('Rename task'));
    await _settleWidgetTest(tester);

    await tester.enterText(find.byType(TextField), 'Clean dishes');
    await tester.tap(find.text('Save'));
    await _settleWidgetTest(tester);

    expect(tasks.taskRenames, 1);
    expect(tasks.currentRooms['Kitchen']!.single.name, 'Clean dishes');

    await tester.tap(find.byTooltip('Delete task'));
    await _settleWidgetTest(tester);

    expect(tasks.taskDeletes, 1);
    expect(tasks.currentRooms['Kitchen'], isEmpty);
    expect(find.text('No tasks in this room yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _disposeFixture(tester, updates);
  });

  testWidgets(
    'Rooms can be renamed and deletion can be cancelled or confirmed',
    (tester) async {
      final updates = _testUpdates();
      final tasks = _TestTasks(updates);

      await _open(tester, ThemeMode.light, tasks, {
        'Kitchen': [const CleaningTask(name: 'Wash dishes')],
      });

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await _settleWidgetTest(tester);
      await tester.tap(find.text('Rename room'));
      await _settleWidgetTest(tester);

      await tester.enterText(find.byType(TextField), 'New Kitchen');
      await tester.tap(find.text('Save'));
      await _settleWidgetTest(tester);

      expect(tasks.roomRenames, 1);
      expect(tasks.currentRooms, contains('New Kitchen'));
      expect(find.text('New Kitchen'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await _settleWidgetTest(tester);
      await tester.tap(find.text('Delete room'));
      await _settleWidgetTest(tester);

      expect(find.text('Delete room'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await _settleWidgetTest(tester);

      expect(tasks.roomDeletes, 0);
      expect(tasks.currentRooms, contains('New Kitchen'));

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await _settleWidgetTest(tester);
      await tester.tap(find.text('Delete room'));
      await _settleWidgetTest(tester);
      await tester.tap(find.text('Delete'));
      await _settleWidgetTest(tester);

      expect(tasks.roomDeletes, 1);
      expect(tasks.currentRooms, isEmpty);
      expect(tester.takeException(), isNull);

      await _disposeFixture(tester, updates);
    },
  );

  testWidgets('Duplicate room shows a message without changing rooms', (
    tester,
  ) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates)..addRoomResult = false;

    await _open(tester, ThemeMode.light, tasks, {});

    await tester.tap(find.byTooltip('Add room'));
    await _settleWidgetTest(tester);

    await tester.enterText(find.byType(TextField), 'Kitchen');
    await tester.tap(find.text('Save Room'));
    await _settleWidgetTest(tester);

    expect(tasks.roomAdds, 1);
    expect(find.text('This room already exists.'), findsOneWidget);
    expect(tasks.currentRooms, isEmpty);

    await _disposeFixture(tester, updates);
  });

  testWidgets('Adding a task can be submitted with keyboard or cancelled', (
    tester,
  ) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates);

    await _open(tester, ThemeMode.light, tasks, {
      'Kitchen': [const CleaningTask(name: 'Wash dishes')],
    });

    await tester.ensureVisible(find.text('Add Task'));
    await tester.tap(find.text('Add Task'));
    await _settleWidgetTest(tester);

    await tester.enterText(find.byType(TextField), 'Clean fridge');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _settleWidgetTest(tester);

    expect(tasks.taskAdds, 1);
    expect(tasks.currentRooms['Kitchen']!.last.name, 'Clean fridge');

    await tester.ensureVisible(find.text('Add Task'));
    await tester.tap(find.text('Add Task'));
    await _settleWidgetTest(tester);

    await tester.tap(find.text('Cancel'));
    await _settleWidgetTest(tester);

    expect(tasks.taskAdds, 1);

    await _disposeFixture(tester, updates);
  });

  testWidgets('Saving errors display the appropriate message', (tester) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates)
      ..addRoomError = StateError('Room could not be saved.');

    await _open(tester, ThemeMode.light, tasks, {});

    await tester.tap(find.byTooltip('Add room'));
    await _settleWidgetTest(tester);

    await tester.enterText(find.byType(TextField), 'Bedroom');
    await tester.tap(find.text('Save Room'));
    await _settleWidgetTest(tester);

    expect(find.text('Room could not be saved.'), findsOneWidget);

    await _disposeFixture(tester, updates);
  });

  testWidgets('Generic saving errors show connection message', (tester) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates)
      ..addRoomError = Exception('Network failure');

    await _open(tester, ThemeMode.light, tasks, {});

    await tester.tap(find.byTooltip('Add room'));
    await _settleWidgetTest(tester);

    await tester.enterText(find.byType(TextField), 'Bedroom');
    await tester.tap(find.text('Save Room'));
    await _settleWidgetTest(tester);

    expect(
      find.text('Unable to save. Check your connection and try again.'),
      findsOneWidget,
    );

    await _disposeFixture(tester, updates);
  });

  testWidgets('Failed task rename shows an error message', (tester) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates)..renameTaskResult = false;

    await _open(tester, ThemeMode.light, tasks, {
      'Kitchen': [
        const CleaningTask(name: 'Wash dishes'),
        const CleaningTask(name: 'Clean floor'),
      ],
    });

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await _settleWidgetTest(tester);
    await tester.tap(find.text('Manage tasks'));
    await _settleWidgetTest(tester);

    await tester.tap(find.byTooltip('Rename task').first);
    await _settleWidgetTest(tester);

    await tester.enterText(find.byType(TextField), 'Clean dishes');
    await tester.tap(find.text('Save'));
    await _settleWidgetTest(tester);

    expect(tasks.taskRenames, 1);
    expect(find.text('Could not rename task.'), findsOneWidget);
    expect(tasks.currentRooms['Kitchen']!.first.name, 'Wash dishes');

    await _disposeFixture(tester, updates);
  });

  testWidgets('Failed room rename and deletion show error messages', (
    tester,
  ) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates)
      ..renameRoomResult = false
      ..deleteRoomResult = false;

    await _open(tester, ThemeMode.light, tasks, {
      'Kitchen': [const CleaningTask(name: 'Wash dishes')],
    });

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await _settleWidgetTest(tester);
    await tester.tap(find.text('Rename room'));
    await _settleWidgetTest(tester);

    await tester.enterText(find.byType(TextField), 'New Kitchen');
    await tester.tap(find.text('Save'));
    await _settleWidgetTest(tester);

    expect(tasks.roomRenames, 1);
    expect(
      find.text('Could not rename room. Check the name and try again.'),
      findsOneWidget,
    );
    expect(tasks.currentRooms, contains('Kitchen'));

    await tester.pump(const Duration(seconds: 4));

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await _settleWidgetTest(tester);
    await tester.tap(find.text('Delete room'));
    await _settleWidgetTest(tester);
    await tester.tap(find.text('Delete'));
    await _settleWidgetTest(tester);

    expect(tasks.roomDeletes, 1);
    expect(
      find.text('Could not delete room. Please try again.'),
      findsOneWidget,
    );
    expect(tasks.currentRooms, contains('Kitchen'));

    await _disposeFixture(tester, updates);
  });

  testWidgets('Management panel displays multiple tasks and retries errors', (
    tester,
  ) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates);

    final initial = {
      'Kitchen': [
        const CleaningTask(name: 'Wash dishes'),
        const CleaningTask(name: 'Clean floor'),
      ],
    };

    await _open(tester, ThemeMode.light, tasks, initial);

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await _settleWidgetTest(tester);
    await tester.tap(find.text('Manage tasks'));
    await _settleWidgetTest(tester);

    expect(find.text('Wash dishes'), findsWidgets);
    expect(find.text('Clean floor'), findsWidgets);
    expect(find.byType(Divider), findsWidgets);

    updates.addError(Exception('Stream failure'));
    await _settleWidgetTest(tester);

    expect(find.text('Could not load tasks. Retry'), findsOneWidget);

    await tester.tap(find.text('Could not load tasks. Retry'));
    await tester.pump();

    updates.add(initial);
    await _settleWidgetTest(tester);

    expect(find.text('Manage tasks - Kitchen'), findsOneWidget);
    expect(find.text('Wash dishes'), findsWidgets);

    await _disposeFixture(tester, updates);
  });

  testWidgets('Main page retries when cleaning tasks fail to load', (
    tester,
  ) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates);

    await _open(tester, ThemeMode.light, tasks, {});

    updates.addError(Exception('Stream failure'));
    await _settleWidgetTest(tester);

    expect(find.text('Unable to load cleaning tasks.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();

    updates.add({
      'Kitchen': [const CleaningTask(name: 'Wash dishes')],
    });
    await _settleWidgetTest(tester);

    expect(find.text('Unable to load cleaning tasks.'), findsNothing);
    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.text('Wash dishes'), findsOneWidget);

    await _disposeFixture(tester, updates);
  });

  testWidgets('No active group displays the empty group message', (
    tester,
  ) async {
    final updates = _testUpdates();
    final tasks = _TestTasks(updates);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeGroupsProvider.overrideWith(_NoActiveTestGroups.new),
          cleaningTasksProvider.overrideWith(() => tasks),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const CleaningTasksPage(),
        ),
      ),
    );

    await _settleWidgetTest(tester);

    expect(find.text('No active home group'), findsOneWidget);
    expect(
      find.text(
        'Create or select a home group first to organize cleaning tasks by room.',
      ),
      findsOneWidget,
    );

    await _disposeFixture(tester, updates);
  });

  testWidgets('Rooms are sorted and focused room is displayed first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;

    final updates = _testUpdates();
    final tasks = _TestTasks(updates);

    await _open(tester, ThemeMode.light, tasks, {
      'zeta': [],
      'Living Room': [],
      'Bathroom': [],
      'alpha': [],
      'Kitchen': [],
    }, focusedRoom: 'zeta');

    final roomNames = ['zeta', 'Kitchen', 'Bathroom', 'Living Room', 'alpha'];

    final positions = [
      for (final name in roomNames) tester.getTopLeft(find.text(name).first).dy,
    ];

    for (var i = 0; i < positions.length - 1; i++) {
      expect(positions[i], lessThan(positions[i + 1]));
    }

    await _disposeFixture(tester, updates);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
