import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/design_tokens.dart';
import '../../providers.dart';
import 'widgets/weekday_pill.dart';
import 'add_shift_page.dart';
export 'add_shift_page.dart';
part 'widgets/day_schedule_card.dart';

enum _DayMenuAction { editShifts, deleteShifts }

class WeeklySchedulePage extends ConsumerStatefulWidget {
  final void Function(String room)? onOpenRoom;

  const WeeklySchedulePage({super.key, this.onOpenRoom});

  @override
  ConsumerState<WeeklySchedulePage> createState() => _WeeklySchedulePageState();
}

class _WeeklySchedulePageState extends ConsumerState<WeeklySchedulePage>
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
      unawaited(ref.read(weeklyScheduleProvider.notifier).checkWeekRollover());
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
      unawaited(ref.read(weeklyScheduleProvider.notifier).checkWeekRollover());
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
          content: Text('Shift saved, but reminders could not be updated.'),
        ),
      );
    }
  }

  Map<String, List<CleaningTask>> _currentTasksByRoom(HomeGroup activeGroup) {
    final cleaningTasks = ref.read(cleaningTasksProvider);
    return cleaningTasks[activeGroup] ?? <String, List<CleaningTask>>{};
  }

  List<GroupMember> _currentMembers(HomeGroup activeGroup) {
    return ref.read(groupMembersProvider)[activeGroup.id] ??
        const <GroupMember>[];
  }

  bool _shiftDataReady(HomeGroup group) {
    final membersLoaded = ref.read(groupMembersProvider).containsKey(group.id);
    final roomsLoaded = ref.read(cleaningTasksProvider).containsKey(group);

    if (membersLoaded && roomsLoaded) return true;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Loading rooms and roommates. Please try again.'),
      ),
    );

    return false;
  }

  Future<void> addShift(String day) async {
    final activeGroup = ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    if (!_shiftDataReady(activeGroup)) return;

    final newShift = await Navigator.of(context).push<CleaningShift>(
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

    await ref
        .read(weeklyScheduleProvider.notifier)
        .addShift(activeGroup, day, newShift);

    await _refreshReminders();
  }

  Future<void> _editShift(
    HomeGroup activeGroup,
    String day,
    int shiftIndex,
    CleaningShift existingShift,
  ) async {
    if (!_shiftDataReady(activeGroup)) return;

    final updatedShift = await Navigator.of(context).push<CleaningShift>(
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

    await ref
        .read(weeklyScheduleProvider.notifier)
        .updateShift(activeGroup, day, shiftIndex, updatedShift);

    await _refreshReminders();
  }

  Future<void> _deleteShift(
    HomeGroup activeGroup,
    String day,
    int shiftIndex,
  ) async {
    await ref
        .read(weeklyScheduleProvider.notifier)
        .deleteShift(activeGroup, day, shiftIndex);

    await _refreshReminders();
  }

  Future<void> _manageShiftsModal(
    HomeGroup activeGroup,
    String dayName, {
    required bool deleteMode,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, _) {
            final latestGroup =
                sheetRef.watch(homeGroupsProvider).activeGroup ?? activeGroup;
            final scheduleMap =
                sheetRef.watch(weeklyScheduleProvider)[latestGroup] ??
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
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      deleteMode
                          ? 'Tap the trash icon to remove a shift from this day.'
                          : 'Tap the edit icon to modify a shift.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (shifts.isEmpty)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No shifts scheduled for this day.',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: shifts.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: Theme.of(context).dividerColor,
                          ),
                          itemBuilder: (context, index) {
                            final shift = shifts[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                shift.room,
                                style: TextStyle(
                                  color: shift.isCompleted
                                      ? Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant
                                      : Theme.of(context).colorScheme.onSurface,
                                  decoration: shift.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                shift.task.isEmpty
                                    ? shift.assignedTo
                                    : '${shift.assignedTo} - ${shift.task}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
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
                                      ? Theme.of(context).colorScheme.error
                                      : Theme.of(context).colorScheme.primary,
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
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;

    final weeklySchedule = ref.watch(weeklyScheduleProvider);

    ref.watch(groupMembersProvider);
    ref.watch(cleaningTasksProvider);

    if (activeGroup == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            'Weekly Schedule',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              color: Theme.of(context).cardColor,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 44,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No active home group',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Create or select a home group first to organize weekly cleaning shifts.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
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

    final shiftsByDay = weeklySchedule[activeGroup] ?? initialWeeklySchedule();
    final todayName = _currentWeekdayName();

    final daysToDisplay = _showAllWeek ? _weekdays : <String>[_selectedDay];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Weekly Schedule',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Text(
            'Cleaning schedule',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Organize shifts across the week.',
            style: TextStyle(
              fontSize: 15,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                    return Theme.of(context).colorScheme.primary;
                  }
                  return Theme.of(context).cardColor;
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return Theme.of(context).colorScheme.onPrimary;
                  }
                  return Theme.of(context).colorScheme.onSurface;
                }),
                side: WidgetStatePropertyAll(
                  BorderSide(color: Theme.of(context).dividerColor),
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
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text(
                    'All week',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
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
            color: Theme.of(context).cardColor,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                children: [
                  for (final day in _weekdays)
                    Expanded(
                      child: WeekdayPill(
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
                    .setShiftCompleted(activeGroup, day, index, value);

                await _refreshReminders();
              },
              onOpenRoom: widget.onOpenRoom,
              onAddShift: () => addShift(day),
              onMenuSelected: (action) {
                switch (action) {
                  case _DayMenuAction.editShifts:
                    _manageShiftsModal(activeGroup, day, deleteMode: false);
                  case _DayMenuAction.deleteShifts:
                    _manageShiftsModal(activeGroup, day, deleteMode: true);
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
