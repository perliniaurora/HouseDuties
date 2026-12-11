
/*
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

  Future<void> _refreshReminders() async {
    if (!ref.read(reminderSettingsProvider).reminder) {
      return;
    }

    try {
      await ref
          .read(reminderSettingsProvider.notifier)
          .refreshWeeklyCleaningReminders();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Shift saved, but reminders could not be updated.',
          ),
        ),
      );
    }
  }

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

    final roommates =
        ref.read(roommatesProvider)[activeGroup.id] ??
            const <String>[];

    final newShift = await Navigator.of(context)
        .push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(
          day: day,
          tasksByRoom: tasksByRoom,
          roommates: roommates,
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

    await _refreshReminders();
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
                      onChanged: (bool? value) async {
                        ref
                            .read(weeklyScheduleProvider.notifier)
                            .setShiftCompleted(
                              activeGroup,
                              day.key,
                              index,
                              value ?? false,
                            );

                        await _refreshReminders();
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
  final List<String> roommates;

  const AddShiftPage({
    super.key,
    required this.day,
    required this.tasksByRoom,
    required this.roommates,
  });

  @override
  State<AddShiftPage> createState() =>
      _AddShiftPageState();
}

class _AddShiftPageState extends State<AddShiftPage> {
  String? selectedRoommate;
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
    final roommate = selectedRoommate;
    final index = selectedTaskIndex;

    if (index == null ||
        index >= tasks.length ||
        roommate == null) {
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
          DropdownButtonFormField<String>(
            initialValue: selectedRoommate,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Assigned to',
              border: OutlineInputBorder(),
            ),
            hint: const Text('Select a roommate'),
            items: [
              for (final roommate in widget.roommates)
                DropdownMenuItem<String>(
                  value: roommate,
                  child: Text(roommate),
                ),
            ],
            onChanged: widget.roommates.isEmpty
                ? null
                : (value) {
                    setState(() {
                      selectedRoommate = value;
                    });
                  },
          ),

          if (widget.roommates.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'No roommates available. '
                'Add a roommate in Groups first.',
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
*/


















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
  Future<void> _refreshReminders() async {
    if (!ref.read(reminderSettingsProvider).reminder) {
      return;
    }

    try {
      await ref
          .read(reminderSettingsProvider.notifier)
          .refreshWeeklyCleaningReminders();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Shift saved, but reminders could not be updated.',
          ),
        ),
      );
    }
  }

  Future<void> addShift(String day) async {
    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    final cleaningTasks = ref.read(cleaningTasksProvider);

    final tasksByRoom =
        cleaningTasks[activeGroup] ?? initialCleaningTasks();

    final members =
        ref.read(groupMembersProvider)[activeGroup.id] ??
            const <GroupMember>[];

    final newShift = await Navigator.of(context)
        .push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(
          day: day,
          tasksByRoom: tasksByRoom,
          members: members,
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

    await _refreshReminders();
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
                      onChanged: (bool? value) async {
                        ref
                            .read(weeklyScheduleProvider.notifier)
                            .setShiftCompleted(
                              activeGroup,
                              day.key,
                              index,
                              value ?? false,
                            );

                        await _refreshReminders();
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
  final List<GroupMember> members;

  const AddShiftPage({
    super.key,
    required this.day,
    required this.tasksByRoom,
    required this.members,
  });

  @override
  State<AddShiftPage> createState() =>
      _AddShiftPageState();
}

class _AddShiftPageState extends State<AddShiftPage> {
  String? selectedRoommateUid;
  int? selectedTaskIndex;

  List<MapEntry<String, String>> get availableTasks {
    return [
      for (final room in widget.tasksByRoom.entries)
        for (final task in room.value)
          MapEntry(room.key, task.name),
    ];
  }

  void saveShift() {
    final tasks = availableTasks;
    final roommateUid = selectedRoommateUid;
    final index = selectedTaskIndex;

    if (index == null ||
        index >= tasks.length ||
        roommateUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Select a cleaning task and select a roommate.',
          ),
        ),
      );
      return;
    }

    GroupMember? selectedMember;
    for (final member in widget.members) {
      if (member.uid == roommateUid) {
        selectedMember = member;
        break;
      }
    }

    if (selectedMember == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Selected roommate is no longer available.',
          ),
        ),
      );
      return;
    }

    final selectedTask = tasks[index];

    final newShift = CleaningShift(
      task: selectedTask.value,
      room: selectedTask.key,
      assignedTo: selectedMember.displayName,
      assignedToUid: selectedMember.uid,
    );

    Navigator.of(context).pop(newShift);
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

          // ASSIGN THE SHIFT TO A ROOMMATE BY UID
          DropdownButtonFormField<String>(
            initialValue: selectedRoommateUid,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Assigned to',
              border: OutlineInputBorder(),
            ),
            hint: const Text('Select a roommate'),
            items: [
              for (final member in widget.members)
                DropdownMenuItem<String>(
                  value: member.uid,
                  child: Text(member.displayName),
                ),
            ],
            onChanged: widget.members.isEmpty
                ? null
                : (value) {
                    setState(() {
                      selectedRoommateUid = value;
                    });
                  },
          ),

          if (widget.members.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'No roommates available. '
                'Add a roommate in Groups first.',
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