import 'package:flutter/material.dart';

import '../../models/cleaning_shift.dart';
import '../../models/cleaning_task.dart';
import '../../models/group_member.dart';

class AddShiftPage extends StatefulWidget {
  final String day;
  final Map<String, List<CleaningTask>> tasksByRoom;
  final List<GroupMember> members;
  final CleaningShift? initialShift;

  const AddShiftPage({
    super.key,
    required this.day,
    required this.tasksByRoom,
    required this.members,
    this.initialShift,
  });

  @override
  State<AddShiftPage> createState() => _AddShiftPageState();
}

class _AddShiftPageState extends State<AddShiftPage> {
  String? selectedRoommateUid;
  int? selectedTaskIndex;

  List<MapEntry<String, String>> get availableTasks {
    return [
      for (final room in widget.tasksByRoom.entries)
        for (final task in room.value) MapEntry(room.key, task.name),
    ];
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialShift;
    if (initial == null) return;

    final tasks = availableTasks;
    for (int i = 0; i < tasks.length; i++) {
      if (tasks[i].key == initial.room && tasks[i].value == initial.task) {
        selectedTaskIndex = i;
        break;
      }
    }

    if (initial.assignedToUid.isNotEmpty) {
      for (final member in widget.members) {
        if (member.uid == initial.assignedToUid) {
          selectedRoommateUid = member.uid;
          break;
        }
      }
    }

    if (selectedRoommateUid == null && initial.assignedTo.isNotEmpty) {
      for (final member in widget.members) {
        if (member.displayName == initial.assignedTo) {
          selectedRoommateUid = member.uid;
          break;
        }
      }
    }
  }

  void saveShift() {
    final tasks = availableTasks;
    final roommateUid = selectedRoommateUid;
    final index = selectedTaskIndex;

    if (index == null || index >= tasks.length || roommateUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a cleaning task and select a roommate.'),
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
          content: Text('Selected roommate is no longer available.'),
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
      isCompleted: widget.initialShift?.isCompleted ?? false,
    );

    Navigator.of(context).pop(newShift);
  }

  @override
  Widget build(BuildContext context) {
    final tasks = availableTasks;
    final isEditing = widget.initialShift != null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          isEditing
              ? 'Edit Shift - ${widget.day}'
              : 'Add Shift - ${widget.day}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: Theme.of(context).cardColor,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isEditing
                        ? 'Edit cleaning shift'
                        : 'Create a cleaning shift',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // SELECT AN EXISTING CLEANING TASK
                  DropdownButtonFormField<int>(
                    initialValue: selectedTaskIndex,
                    isExpanded: true,
                    dropdownColor: Theme.of(context).cardColor,
                    decoration: InputDecoration(
                      labelText: 'Cleaning task',
                      filled: true,
                      fillColor: Theme.of(context).scaffoldBackgroundColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
                    ),
                    hint: const Text('Select a task'),
                    items: [
                      for (int index = 0; index < tasks.length; index++)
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
                    Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'No cleaning tasks available. '
                        'Add a task in Cleaning Tasks first.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),

                  // ASSIGN THE SHIFT TO A ROOMMATE BY UID
                  DropdownButtonFormField<String>(
                    initialValue: selectedRoommateUid,
                    isExpanded: true,
                    dropdownColor: Theme.of(context).cardColor,
                    decoration: InputDecoration(
                      labelText: 'Assigned to',
                      filled: true,
                      fillColor: Theme.of(context).scaffoldBackgroundColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: Theme.of(context).dividerColor,
                        ),
                      ),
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
                    Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'No roommates available. '
                        'Add a roommate in Groups first.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),

                  const SizedBox(height: 24),

                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: saveShift,
                    child: Text(
                      isEditing ? 'Update Shift' : 'Save Shift',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
