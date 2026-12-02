
import 'package:flutter/material.dart';

class CleaningTask {
  final String name;
  bool isCompleted;

  CleaningTask({
    required this.name,
    this.isCompleted = false,
  });
}

class CleaningTasksPage extends StatefulWidget {
  const CleaningTasksPage({super.key});

  @override
  State<CleaningTasksPage> createState() => _CleaningTasksPageState();
}

class _CleaningTasksPageState extends State<CleaningTasksPage> {
  final Map<String, List<CleaningTask>> tasksByRoom = {
    'Kitchen': [
      CleaningTask(name: 'Wash the dishes'),
      CleaningTask(name: 'Clean the stove'),
      CleaningTask(name: 'Take out the trash'),
    ],
    'Bathroom': [
      CleaningTask(name: 'Clean the sink'),
      CleaningTask(name: 'Clean the shower'),
      CleaningTask(name: 'Clean the toilet'),
    ],
    'Living Room': [
      CleaningTask(name: 'Vacuum the floor'),
      CleaningTask(name: 'Dust the furniture'),
      CleaningTask(name: 'Tidy up the room'),
    ],
  };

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

    setState(() {
      tasksByRoom[roomName]!.add(
        CleaningTask(name: newTask),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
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
          const Text('Check off tasks when they are completed.'),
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

                  for (final task in room.value)
                    CheckboxListTile(
                      title: Text(task.name),
                      value: task.isCompleted,
                      onChanged: (bool? value) {
                        setState(() {
                          task.isCompleted = value ?? false;
                        });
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
