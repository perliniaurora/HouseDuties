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

class _TestTasks extends CleaningTasksNotifier {
  final StreamController<RoomTasksMap> updates;
  _TestTasks(this.updates);

  int imports = 0;
  ({String room, String task, bool createRoom})? custom;

  @override
  GroupTasksMap build() => {};

  @override
  Future<int> importSuggestedTasks(HomeGroup group) async {
    expect(group.id, _group.id);
    imports++;
    updates.add(initialCleaningTasks());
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
    updates.add({
      roomName: [CleaningTask(name: taskName)],
    });
    return 1;
  }
}

Future<void> _open(
  WidgetTester tester,
  ThemeMode mode,
  _TestTasks tasks,
  RoomTasksMap initial,
) async {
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
        home: const CleaningTasksPage(),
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
}
