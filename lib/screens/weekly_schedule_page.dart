
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

class WeeklySchedulePage extends ConsumerStatefulWidget {
  const WeeklySchedulePage({super.key});

  @override
  ConsumerState<WeeklySchedulePage> createState() =>
      _WeeklySchedulePageState();
}

class _WeeklySchedulePageState
    extends ConsumerState<WeeklySchedulePage> {

  Future<void> addShift(String day) async {
    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    // Read the cleaning tasks of the active home group.
    final cleaningTasks = ref.read(cleaningTasksProvider);

    final tasksByRoom =
        cleaningTasks[activeGroup] ?? initialCleaningTasks();

    final newShift = await Navigator.of(context)
        .push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(
          day: day,
          tasksByRoom: tasksByRoom,
        ),
      ),
    );

    if (!mounted || newShift == null) {
      return;
    }

    ref.read(weeklyScheduleProvider.notifier).addShift(
          activeGroup,
          day,
          newShift,
        );
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup =
        ref.watch(homeGroupsProvider).activeGroup;

    final weeklySchedule =
        ref.watch(weeklyScheduleProvider);

    if (activeGroup == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Weekly Schedule'),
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

    final shiftsByDay =
        weeklySchedule[activeGroup] ?? initialWeeklySchedule();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly Schedule'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Cleaning schedule',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Organize cleaning shifts with your roommates.',
          ),
          const SizedBox(height: 16),

          for (final day in shiftsByDay.entries)
            Card(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      day.key,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  for (int index = 0;
                      index < day.value.length;
                      index++)
                    CheckboxListTile(
                      title: Text(
                        day.value[index].task,
                      ),
                      subtitle: Text(
                        '${day.value[index].room}\n'
                        'Assigned to: ${day.value[index].assignedTo}',
                      ),
                      value: day.value[index].isCompleted,
                      onChanged: (bool? value) {
                        ref
                            .read(weeklyScheduleProvider.notifier)
                            .setShiftCompleted(
                              activeGroup,
                              day.key,
                              index,
                              value ?? false,
                            );
                      },
                    ),

                  if (day.value.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      child: Text(
                        'No shifts scheduled.',
                      ),
                    ),

                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: TextButton.icon(
                      onPressed: () {
                        addShift(day.key);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add Shift'),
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

class AddShiftPage extends StatefulWidget {
  final String day;
  final Map<String, List<CleaningTask>> tasksByRoom;

  const AddShiftPage({
    super.key,
    required this.day,
    required this.tasksByRoom,
  });

  @override
  State<AddShiftPage> createState() =>
      _AddShiftPageState();
}

class _AddShiftPageState extends State<AddShiftPage> {
  final TextEditingController _roommateController =
      TextEditingController();

  int? selectedTaskIndex;

  // Collect the existing cleaning tasks from all rooms.
  List<MapEntry<String, String>> get availableTasks {
    return [
      for (final room in widget.tasksByRoom.entries)
        for (final task in room.value)
          MapEntry(room.key, task.name),
    ];
  }

  void saveShift() {
    final tasks = availableTasks;
    final roommate = _roommateController.text.trim();
    final index = selectedTaskIndex;

    if (index == null ||
        index >= tasks.length ||
        roommate.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Select a cleaning task and enter a roommate.',
          ),
        ),
      );
      return;
    }

    final selectedTask = tasks[index];

    final newShift = CleaningShift(
      task: selectedTask.value,
      room: selectedTask.key,
      assignedTo: roommate,
    );

    Navigator.of(context).pop(newShift);
  }

  @override
  void dispose() {
    _roommateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = availableTasks;

    return Scaffold(
      appBar: AppBar(
        title: Text('Add Shift - ${widget.day}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Create a cleaning shift',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 24),

          // SELECT AN EXISTING CLEANING TASK
          DropdownButtonFormField<int>(
            initialValue: selectedTaskIndex,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Cleaning task',
              border: OutlineInputBorder(),
            ),
            hint: const Text('Select a task'),
            items: [
              for (int index = 0;
                  index < tasks.length;
                  index++)
                DropdownMenuItem<int>(
                  value: index,
                  child: Text(
                    '${tasks[index].value} (${tasks[index].key})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: tasks.isEmpty
                ? null
                : (value) {
                    setState(() {
                      selectedTaskIndex = value;
                    });
                  },
          ),

          if (tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'No cleaning tasks available. '
                'Add a task in Cleaning Tasks first.',
              ),
            ),

          const SizedBox(height: 16),

          // ASSIGN THE SHIFT TO A ROOMMATE
          TextField(
            controller: _roommateController,
            decoration: const InputDecoration(
              labelText: 'Assigned to',
              hintText: 'e.g. Aurora',
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 24),

          FilledButton(
            onPressed: saveShift,
            child: const Text('Save Shift'),
          ),
        ],
      ),
    );
  }
}
