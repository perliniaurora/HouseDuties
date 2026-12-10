
/*
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

class CleaningTasksPage extends ConsumerStatefulWidget {
  const CleaningTasksPage({super.key});

  @override
  ConsumerState<CleaningTasksPage> createState() =>
      _CleaningTasksPageState();
}

class _CleaningTasksPageState
    extends ConsumerState<CleaningTasksPage> {

  Future<void> addRoom() async {
    final roomName = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (context) => const AddRoomPage(),
      ),
    );

    if (!mounted || roomName == null || roomName.isEmpty) {
      return;
    }

    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    final added = ref
        .read(cleaningTasksProvider.notifier)
        .addRoom(activeGroup, roomName);

    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This room already exists.'),
        ),
      );
    }
  }

  Future<void> addTask(String roomName) async {
    String taskName = '';

    final newTask = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Add task to $roomName'),
          content: TextField(
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Task name',
              hintText: 'e.g. Clean the fridge',
            ),
            onChanged: (value) {
              taskName = value;
            },
            onSubmitted: (value) {
              Navigator.pop(dialogContext, value.trim());
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, taskName.trim());
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (!mounted || newTask == null || newTask.isEmpty) {
      return;
    }

    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    ref.read(cleaningTasksProvider.notifier).addTask(
          activeGroup,
          roomName,
          newTask,
        );
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup =
        ref.watch(homeGroupsProvider).activeGroup;

    final cleaningTasks = ref.watch(cleaningTasksProvider);

    if (activeGroup == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Cleaning Tasks'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Create or select a home group first.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18),
            ),
          ),
        ),
      );
    }

    final tasksByRoom =
        cleaningTasks[activeGroup] ?? initialCleaningTasks();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cleaning Tasks'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Tasks by room',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Check off tasks when they are completed.',
          ),
          const SizedBox(height: 16),

          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: addRoom,
              icon: const Icon(Icons.add),
              label: const Text('Add Room'),
            ),
          ),

          const SizedBox(height: 16),

          for (final room in tasksByRoom.entries)
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      room.key,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  for (int index = 0;
                      index < room.value.length;
                      index++)
                    CheckboxListTile(
                      title: Text(room.value[index].name),
                      value: room.value[index].isCompleted,
                      onChanged: (bool? value) {
                        ref
                            .read(cleaningTasksProvider.notifier)
                            .setTaskCompleted(
                              activeGroup,
                              room.key,
                              index,
                              value ?? false,
                            );
                      },
                    ),

                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: TextButton.icon(
                      onPressed: () {
                        addTask(room.key);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Task'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class AddRoomPage extends StatefulWidget {
  const AddRoomPage({super.key});

  @override
  State<AddRoomPage> createState() => _AddRoomPageState();
}

class _AddRoomPageState extends State<AddRoomPage> {
  final TextEditingController _roomController =
      TextEditingController();

  void _saveRoom() {
    final roomName = _roomController.text.trim();

    if (roomName.isEmpty) {
      return;
    }

    Navigator.of(context).pop(roomName);
  }

  @override
  void dispose() {
    _roomController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Room'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Enter the name of the new room.',
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _roomController,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Room name',
                hintText: 'e.g. Bedroom',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) {
                _saveRoom();
              },
            ),

            const SizedBox(height: 24),

            FilledButton(
              onPressed: _saveRoom,
              child: const Text('Save Room'),
            ),
          ],
        ),
      ),
    );
  }
}
*/




























import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

class CleaningTasksPage extends ConsumerStatefulWidget {
  const CleaningTasksPage({super.key});

  @override
  ConsumerState<CleaningTasksPage> createState() =>
      _CleaningTasksPageState();
}

class _CleaningTasksPageState
    extends ConsumerState<CleaningTasksPage> {

  Future<void> addRoom() async {
    final roomName = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (context) => const AddRoomPage(),
      ),
    );

    if (!mounted || roomName == null || roomName.isEmpty) {
      return;
    }

    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    final added = await ref
        .read(cleaningTasksProvider.notifier)
        .addRoom(activeGroup, roomName);

    if (!mounted) return;

    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This room already exists.'),
        ),
      );
    }
  }

  Future<void> addTask(String roomName) async {
    String taskName = '';

    final newTask = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Add task to $roomName'),
          content: TextField(
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Task name',
              hintText: 'e.g. Clean the fridge',
            ),
            onChanged: (value) {
              taskName = value;
            },
            onSubmitted: (value) {
              Navigator.pop(dialogContext, value.trim());
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, taskName.trim());
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (!mounted || newTask == null || newTask.isEmpty) {
      return;
    }

    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    await ref.read(cleaningTasksProvider.notifier).addTask(
          activeGroup,
          roomName,
          newTask,
        );
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup =
        ref.watch(homeGroupsProvider).activeGroup;

    final cleaningTasks = ref.watch(cleaningTasksProvider);

    if (activeGroup == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Cleaning Tasks'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Create or select a home group first.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18),
            ),
          ),
        ),
      );
    }

    final tasksByRoom =
        cleaningTasks[activeGroup] ?? initialCleaningTasks();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cleaning Tasks'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Tasks by room',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Check off tasks when they are completed.',
          ),
          const SizedBox(height: 16),

          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: addRoom,
              icon: const Icon(Icons.add),
              label: const Text('Add Room'),
            ),
          ),

          const SizedBox(height: 16),

          for (final room in tasksByRoom.entries)
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      room.key,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  for (int index = 0;
                      index < room.value.length;
                      index++)
                    CheckboxListTile(
                      title: Text(room.value[index].name),
                      value: room.value[index].isCompleted,
                      onChanged: (bool? value) {
                        ref
                            .read(cleaningTasksProvider.notifier)
                            .setTaskCompleted(
                              activeGroup,
                              room.key,
                              index,
                              value ?? false,
                            );
                      },
                    ),

                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: TextButton.icon(
                      onPressed: () {
                        addTask(room.key);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Task'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class AddRoomPage extends StatefulWidget {
  const AddRoomPage({super.key});

  @override
  State<AddRoomPage> createState() => _AddRoomPageState();
}

class _AddRoomPageState extends State<AddRoomPage> {
  final TextEditingController _roomController =
      TextEditingController();

  void _saveRoom() {
    final roomName = _roomController.text.trim();

    if (roomName.isEmpty) {
      return;
    }

    Navigator.of(context).pop(roomName);
  }

  @override
  void dispose() {
    _roomController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Room'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Enter the name of the new room.',
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _roomController,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Room name',
                hintText: 'e.g. Bedroom',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) {
                _saveRoom();
              },
            ),

            const SizedBox(height: 24),

            FilledButton(
              onPressed: _saveRoom,
              child: const Text('Save Room'),
            ),
          ],
        ),
      ),
    );
  }
}