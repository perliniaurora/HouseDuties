



import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_theme.dart';
import '../../providers.dart';

enum _DayMenuAction {
  editShifts,
  deleteShifts,
}

class WeeklySchedulePage extends ConsumerStatefulWidget {
  const WeeklySchedulePage({super.key});

  @override
  ConsumerState<WeeklySchedulePage> createState() =>
      _WeeklySchedulePageState();
}

class _WeeklySchedulePageState
    extends ConsumerState<WeeklySchedulePage>
    with WidgetsBindingObserver {
  static const List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static String _currentWeekdayName() {
    final todayIndex = (DateTime.now().weekday - 1).clamp(0, 6);
    return _weekdays[todayIndex];
  }

  String _selectedDay = _currentWeekdayName();
  bool _showAllWeek = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(weeklyScheduleProvider.notifier).checkWeekRollover(),
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {
        _selectedDay = _currentWeekdayName();
      });
      unawaited(
        ref.read(weeklyScheduleProvider.notifier).checkWeekRollover(),
      );
    }
  }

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

  Map<String, List<CleaningTask>> _currentTasksByRoom(HomeGroup activeGroup) {
    final cleaningTasks = ref.read(cleaningTasksProvider);
    return cleaningTasks[activeGroup] ?? initialCleaningTasks();
  }

  List<GroupMember> _currentMembers(HomeGroup activeGroup) {
    return ref.read(groupMembersProvider)[activeGroup.id] ??
        const <GroupMember>[];
  }

  Future<void> addShift(String day) async {
    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    final newShift = await Navigator.of(context)
        .push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(
          day: day,
          tasksByRoom: _currentTasksByRoom(activeGroup),
          members: _currentMembers(activeGroup),
        ),
      ),
    );

    if (!mounted || newShift == null) {
      return;
    }

    await ref.read(weeklyScheduleProvider.notifier).addShift(
          activeGroup,
          day,
          newShift,
        );

    await _refreshReminders();
  }

  Future<void> _editShift(
    HomeGroup activeGroup,
    String day,
    int shiftIndex,
    CleaningShift existingShift,
  ) async {
    final updatedShift = await Navigator.of(context)
        .push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(
          day: day,
          tasksByRoom: _currentTasksByRoom(activeGroup),
          members: _currentMembers(activeGroup),
          initialShift: existingShift,
        ),
      ),
    );

    if (!mounted || updatedShift == null) {
      return;
    }

    await ref.read(weeklyScheduleProvider.notifier).updateShift(
          activeGroup,
          day,
          shiftIndex,
          updatedShift,
        );

    await _refreshReminders();
  }

  Future<void> _deleteShift(
    HomeGroup activeGroup,
    String day,
    int shiftIndex,
  ) async {
    await ref.read(weeklyScheduleProvider.notifier).deleteShift(
          activeGroup,
          day,
          shiftIndex,
        );

    await _refreshReminders();
  }

  Future<void> _manageShiftsModal(
    HomeGroup activeGroup,
    String dayName, {
    required bool deleteMode,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.cardBg,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, _) {
            final latestGroup =
                sheetRef.watch(homeGroupsProvider).activeGroup ??
                    activeGroup;
            final scheduleMap = sheetRef
                    .watch(weeklyScheduleProvider)[latestGroup] ??
                initialWeeklySchedule();
            final shifts = scheduleMap[dayName] ?? const <CleaningShift>[];

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deleteMode
                          ? 'Delete shifts — $dayName'
                          : 'Edit shifts — $dayName',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      deleteMode
                          ? 'Tap the trash icon to remove a shift from this day.'
                          : 'Tap the edit icon to modify a shift.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (shifts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No shifts scheduled for this day.',
                          style: TextStyle(color: AppTheme.inkMuted),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: shifts.length,
                          separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            color: AppTheme.cardBorder,
                          ),
                          itemBuilder: (context, index) {
                            final shift = shifts[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                shift.task,
                                style: TextStyle(
                                  color: shift.isCompleted
                                      ? AppTheme.inkMuted
                                      : AppTheme.inkDark,
                                  decoration: shift.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                '${shift.room} • ${shift.assignedTo}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.inkMuted,
                                ),
                              ),
                              trailing: IconButton(
                                tooltip: deleteMode
                                    ? 'Delete shift'
                                    : 'Edit shift',
                                icon: Icon(
                                  deleteMode
                                      ? Icons.delete_outline
                                      : Icons.edit_outlined,
                                  color: deleteMode
                                      ? Colors.red
                                      : AppTheme.sageAccent,
                                ),
                                onPressed: () async {
                                  if (deleteMode) {
                                    await _deleteShift(
                                      latestGroup,
                                      dayName,
                                      index,
                                    );
                                  } else {
                                    Navigator.of(sheetContext).pop();
                                    await _editShift(
                                      latestGroup,
                                      dayName,
                                      index,
                                      shift,
                                    );
                                  }
                                },
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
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
        backgroundColor: AppTheme.creamBg,
        appBar: AppBar(
          backgroundColor: AppTheme.creamBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text(
            'Weekly Schedule',
            style: TextStyle(
              color: AppTheme.inkDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              color: AppTheme.cardBg,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: AppTheme.cardBorder),
              ),
              child: const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 44,
                      color: AppTheme.sageAccent,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No active home group',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Create or select a home group first to organize weekly cleaning shifts.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final shiftsByDay =
        weeklySchedule[activeGroup] ?? initialWeeklySchedule();
    final todayName = _currentWeekdayName();

    final daysToDisplay =
        _showAllWeek ? _weekdays : <String>[_selectedDay];

    return Scaffold(
      backgroundColor: AppTheme.creamBg,
      appBar: AppBar(
        backgroundColor: AppTheme.creamBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Weekly Schedule',
          style: TextStyle(
            color: AppTheme.inkDark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          const Text(
            'Cleaning schedule',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Organize shifts across the week.',
            style: TextStyle(
              fontSize: 15,
              color: AppTheme.inkMuted,
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return AppTheme.sageAccent;
                  }
                  return AppTheme.cardBg;
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return Colors.white;
                  }
                  return AppTheme.inkDark;
                }),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: AppTheme.cardBorder),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              segments: const [
                ButtonSegment<bool>(
                  value: false,
                  label: Text(
                    'Single day',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text(
                    'All week',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              selected: <bool>{_showAllWeek},
              onSelectionChanged: (selection) {
                setState(() {
                  _showAllWeek = selection.first;
                });
              },
            ),
          ),

          const SizedBox(height: 16),

          // STRIP SETTIMANALE (MON - SUN)
          Card(
            color: AppTheme.cardBg,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppTheme.cardBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 10,
              ),
              child: Row(
                children: [
                  for (final day in _weekdays)
                    Expanded(
                      child: _WeekdayPill(
                        dayName: day,
                        isSelected: !_showAllWeek && _selectedDay == day,
                        isToday: day == todayName,
                        shifts: shiftsByDay[day] ?? const <CleaningShift>[],
                        onTap: () {
                          setState(() {
                            _selectedDay = day;
                            _showAllWeek = false;
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          for (final day in daysToDisplay) ...[
            _DayScheduleCard(
              dayName: day,
              isToday: day == todayName,
              shifts: shiftsByDay[day] ?? const <CleaningShift>[],
              onToggleShift: (index, value) async {
                await ref
                    .read(weeklyScheduleProvider.notifier)
                    .setShiftCompleted(
                      activeGroup,
                      day,
                      index,
                      value,
                    );

                await _refreshReminders();
              },
              onAddShift: () => addShift(day),
              onMenuSelected: (action) {
                switch (action) {
                  case _DayMenuAction.editShifts:
                    _manageShiftsModal(
                      activeGroup,
                      day,
                      deleteMode: false,
                    );
                  case _DayMenuAction.deleteShifts:
                    _manageShiftsModal(
                      activeGroup,
                      day,
                      deleteMode: true,
                    );
                }
              },
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _WeekdayPill extends StatelessWidget {
  final String dayName;
  final bool isSelected;
  final bool isToday;
  final List<CleaningShift> shifts;
  final VoidCallback onTap;

  const _WeekdayPill({
    required this.dayName,
    required this.isSelected,
    required this.isToday,
    required this.shifts,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shortLabel = dayName.substring(0, 3);
    final hasShifts = shifts.isNotEmpty;
    final allDone =
        hasShifts && shifts.every((shift) => shift.isCompleted);

    Color dotColor;
    if (!hasShifts) {
      dotColor = Colors.transparent;
    } else if (isSelected) {
      dotColor = Colors.white;
    } else if (allDone) {
      dotColor = const Color(0xFF3E7A4D);
    } else {
      dotColor = AppTheme.sageAccent;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.sageAccent
                : isToday
                    ? const Color(0xFFEDE8DF)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                shortLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected || isToday
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : AppTheme.inkDark,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayScheduleCard extends StatelessWidget {
  final String dayName;
  final bool isToday;
  final List<CleaningShift> shifts;
  final Future<void> Function(int index, bool value) onToggleShift;
  final VoidCallback onAddShift;
  final void Function(_DayMenuAction action) onMenuSelected;

  const _DayScheduleCard({
    required this.dayName,
    required this.isToday,
    required this.shifts,
    required this.onToggleShift,
    required this.onAddShift,
    required this.onMenuSelected,
  });

  @override
  Widget build(BuildContext context) {
    final completedCount =
        shifts.where((shift) => shift.isCompleted).length;
    final allDone =
        shifts.isNotEmpty && completedCount == shifts.length;

    return Card(
      color: AppTheme.cardBg,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          dayName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.inkDark,
                          ),
                        ),
                      ),
                      if (isToday) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDDE8FA),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Today',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF355C8C),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: allDone
                              ? const Color(0xFFDDF0E2)
                              : const Color(0xFFEDE8DF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          shifts.isEmpty
                              ? 'Empty'
                              : '$completedCount/${shifts.length}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: allDone
                                ? const Color(0xFF3E7A4D)
                                : AppTheme.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<_DayMenuAction>(
                  icon: const Icon(
                    Icons.more_vert,
                    color: AppTheme.inkMuted,
                  ),
                  color: AppTheme.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppTheme.cardBorder),
                  ),
                  onSelected: onMenuSelected,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _DayMenuAction.editShifts,
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 20,
                            color: AppTheme.inkDark,
                          ),
                          SizedBox(width: 10),
                          Text('Edit shifts'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _DayMenuAction.deleteShifts,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: Colors.red,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete shifts',
                            style: TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (shifts.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: Text(
                'No shifts scheduled for this day.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.inkMuted,
                ),
              ),
            )
          else
            for (int index = 0; index < shifts.length; index++)
              CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10),
                activeColor: AppTheme.sageAccent,
                checkboxShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                title: Text(
                  shifts[index].task,
                  strutStyle: const StrutStyle(
                    fontSize: 16,
                    height: 1.3,
                    forceStrutHeight: true,
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                    color: shifts[index].isCompleted
                        ? AppTheme.inkMuted
                        : AppTheme.inkDark,
                    decoration: shifts[index].isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: AppTheme.inkMuted,
                  ),
                ),
                subtitle: Text(
                  '${shifts[index].room} • Assigned to: ${shifts[index].assignedTo}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.inkMuted,
                  ),
                ),
                value: shifts[index].isCompleted,
                onChanged: (bool? value) {
                  onToggleShift(index, value ?? false);
                },
              ),

          const Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: AppTheme.cardBorder,
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.sageAccent,
              ),
              onPressed: onAddShift,
              icon: const Icon(Icons.add, size: 19),
              label: const Text(
                'Add Shift',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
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
  final CleaningShift? initialShift;

  const AddShiftPage({
    super.key,
    required this.day,
    required this.tasksByRoom,
    required this.members,
    this.initialShift,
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
      isCompleted: widget.initialShift?.isCompleted ?? false,
    );

    Navigator.of(context).pop(newShift);
  }

  @override
  Widget build(BuildContext context) {
    final tasks = availableTasks;
    final isEditing = widget.initialShift != null;

    return Scaffold(
      backgroundColor: AppTheme.creamBg,
      appBar: AppBar(
        backgroundColor: AppTheme.creamBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          isEditing
              ? 'Edit Shift - ${widget.day}'
              : 'Add Shift - ${widget.day}',
          style: const TextStyle(
            color: AppTheme.inkDark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: AppTheme.cardBg,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppTheme.cardBorder),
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
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.inkDark,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // SELECT AN EXISTING CLEANING TASK
                  DropdownButtonFormField<int>(
                    initialValue: selectedTaskIndex,
                    isExpanded: true,
                    dropdownColor: AppTheme.cardBg,
                    decoration: InputDecoration(
                      labelText: 'Cleaning task',
                      filled: true,
                      fillColor: AppTheme.creamBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: AppTheme.cardBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: AppTheme.cardBorder),
                      ),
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
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),

                  // ASSIGN THE SHIFT TO A ROOMMATE BY UID
                  DropdownButtonFormField<String>(
                    initialValue: selectedRoommateUid,
                    isExpanded: true,
                    dropdownColor: AppTheme.cardBg,
                    decoration: InputDecoration(
                      labelText: 'Assigned to',
                      filled: true,
                      fillColor: AppTheme.creamBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: AppTheme.cardBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: AppTheme.cardBorder),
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
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'No roommates available. '
                        'Add a roommate in Groups first.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ),

                  const SizedBox(height: 24),

                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.sageAccent,
                      foregroundColor: Colors.white,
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