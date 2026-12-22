import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/adaptive_layout.dart';

import '../../models/cleaning_shift.dart';
import '../../models/cleaning_task.dart';
import '../../models/group_member.dart';
import '../../providers/holidays_provider.dart';
import '../../utils/schedule_dates.dart';
import '../../utils/calendar_member_colors.dart';
import 'widgets/calendar_color_dot.dart';
import 'widgets/holiday_banner.dart';

class AddShiftPage extends ConsumerStatefulWidget {
  final String day;
  final Map<String, List<CleaningTask>> tasksByRoom;
  final List<GroupMember> members;
  final List<GroupMember>? allMembers;
  final CleaningShift? initialShift;
  final String? dateKey;

  const AddShiftPage({
    super.key,
    required this.day,
    required this.tasksByRoom,
    required this.members,
    this.allMembers,
    this.initialShift,
    this.dateKey,
  });

  @override
  ConsumerState<AddShiftPage> createState() => _AddShiftPageState();
}

class _AddShiftPageState extends ConsumerState<AddShiftPage> {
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

    if (initial.assignedToUid.isEmpty && initial.assignedTo.isNotEmpty) {
      final matches = widget.members
          .where((member) => member.displayName == initial.assignedTo)
          .toList();
      if (matches.length == 1) selectedRoommateUid = matches.single.uid;
    }
  }

  void saveShift() {
    final room = selectedRoom;
    final roommateUid = selectedRoommateUid;

    if (room == null ||
        !availableRooms.contains(room) ||
        (roommateUid == null && widget.members.isNotEmpty)) {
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

    if (selectedMember == null &&
        (widget.members.isNotEmpty ||
            widget.initialShift?.isCompleted == true)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selected roommate is no longer available.'),
        ),
      );
      return;
    }

    final initial = widget.initialShift;
    final selectedUid = selectedMember?.uid ?? '';
    // A profile rename alone must not invalidate an unchanged shift exchange.
    final selectedName =
        initial != null &&
            selectedUid.isNotEmpty &&
            selectedUid == initial.assignedToUid
        ? initial.assignedTo
        : selectedMember?.displayName ?? '';
    final task = initial?.room == room ? initial!.task : '';
    final newShift = initial == null
        ? CleaningShift(
            room: room,
            assignedTo: selectedName,
            assignedToUid: selectedUid,
          )
        : initial.copyWith(
            room: room,
            task: task,
            assignedTo: selectedName,
            assignedToUid: selectedUid,
          );

    Navigator.of(context).pop(newShift);
  }

  @override
  Widget build(BuildContext context) {
    final date = ScheduleDates.fromKey(widget.dateKey ?? '');
    final holiday = date == null
        ? null
        : ref.watch(italianHolidaysProvider(date.year));
    final holidayName = holiday?.asData?.value[widget.dateKey];
    final checkingHoliday =
        holiday != null &&
        holiday.isLoading &&
        !holiday.hasError &&
        holiday.asData == null;
    final rooms = availableRooms;
    final isEditing = widget.initialShift != null;
    final colors = CalendarMemberColors.forMembers(
      widget.allMembers ?? widget.members,
      Theme.of(context).brightness,
    );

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
      body: AdaptiveContent(
        maxWidth: AdaptiveLayout.formMaxWidth,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (checkingHoliday)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text('Checking Italian public holidays…'),
              )
            else if (holidayName != null || holiday?.hasError == true)
              HolidayBanner(
                holidayName: holidayName,
                unavailable: holiday?.hasError == true,
              ),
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
                          'Add a room in Tasks first.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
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
                            child: Row(
                              children: [
                                CalendarColorDot(
                                  color:
                                      colors[member.uid] ??
                                      Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                  size: 12,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    member.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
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
                          'No roommates available on this date. Uncompleted shifts can be saved as Unassigned.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ),

                    const SizedBox(height: 24),

                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: checkingHoliday ? null : saveShift,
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
      ),
    );
  }
}
