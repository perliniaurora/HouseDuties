
import 'package:flutter/material.dart';

class CleaningShift {
  final String task;
  final String assignedTo;
  bool isCompleted;

  CleaningShift({
    required this.task,
    required this.assignedTo,
    this.isCompleted = false,
  });
}

class WeeklySchedulePage extends StatefulWidget {
  const WeeklySchedulePage({super.key});

  @override
  State<WeeklySchedulePage> createState() =>
      _WeeklySchedulePageState();
}

class _WeeklySchedulePageState
    extends State<WeeklySchedulePage> {

  final Map<String, List<CleaningShift>> shiftsByDay = {
    'Monday': [],
    'Tuesday': [],
    'Wednesday': [],
    'Thursday': [],
    'Friday': [],
    'Saturday': [],
    'Sunday': [],
  };

  Future<void> addShift(String day) async {
    final newShift = await Navigator.of(context)
        .push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(day: day),
      ),
    );

    if (!mounted || newShift == null) {
      return;
    }

    setState(() {
      shiftsByDay[day]!.add(newShift);
    });
  }

  @override
  Widget build(BuildContext context) {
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

                  for (final shift in day.value)
                    CheckboxListTile(
                      title: Text(shift.task),
                      subtitle: Text(
                        'Assigned to: ${shift.assignedTo}',
                      ),
                      value: shift.isCompleted,
                      onChanged: (bool? value) {
                        setState(() {
                          shift.isCompleted =
                              value ?? false;
                        });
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

  const AddShiftPage({
    super.key,
    required this.day,
  });

  @override
  State<AddShiftPage> createState() =>
      _AddShiftPageState();
}

class _AddShiftPageState extends State<AddShiftPage> {
  final TextEditingController _taskController =
      TextEditingController();

  final TextEditingController _roommateController =
      TextEditingController();

  void saveShift() {
    final task = _taskController.text.trim();
    final roommate = _roommateController.text.trim();

    if (task.isEmpty || roommate.isEmpty) {
      return;
    }

    final newShift = CleaningShift(
      task: task,
      assignedTo: roommate,
    );

    Navigator.of(context).pop(newShift);
  }

  @override
  void dispose() {
    _taskController.dispose();
    _roommateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Add Shift - ${widget.day}'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Create a cleaning shift',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),

            TextField(
              controller: _taskController,
              decoration: const InputDecoration(
                labelText: 'Cleaning task',
                hintText: 'e.g. Clean the kitchen',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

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
      ),
    );
  }
}
