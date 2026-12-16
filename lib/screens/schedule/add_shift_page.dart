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
  String? selectedRoom;

  List<String> get availableRooms => widget.tasksByRoom.keys.toList();

  @override
  void initState() {
    super.initState();
    final initial = widget.initialShift;
    if (initial == null) return;

    if (availableRooms.contains(initial.room)) {
      selectedRoom = initial.room;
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
    final room = selectedRoom;
    final roommateUid = selectedRoommateUid;

    if (room == null || !availableRooms.contains(room) || roommateUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a room and a roommate.')),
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

    final newShift = CleaningShift(
      room: room,
      assignedTo: selectedMember.displayName,
      assignedToUid: selectedMember.uid,
      isCompleted: widget.initialShift?.isCompleted ?? false,
    );

    Navigator.of(context).pop(newShift);
  }

  @override
  Widget build(BuildContext context) {
    final rooms = availableRooms;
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

                  // SELECT A ROOM
                  DropdownButtonFormField<String>(
                    initialValue: selectedRoom,
                    isExpanded: true,
                    dropdownColor: Theme.of(context).cardColor,
                    decoration: InputDecoration(
                      labelText: 'Room',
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
                    hint: const Text('Select a room'),
                    items: [
                      for (final room in rooms)
                        DropdownMenuItem<String>(
                          value: room,
                          child: Text(
                            room,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: rooms.isEmpty
                        ? null
                        : (value) {
                            setState(() {
                              selectedRoom = value;
                            });
                          },
                  ),

                  if (rooms.isEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'No rooms available. '
                        'Add a room in Cleaning Tasks first.',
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
