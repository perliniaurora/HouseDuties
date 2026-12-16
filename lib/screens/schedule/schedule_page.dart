import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/design_tokens.dart';
import '../../providers.dart';
import '../../utils/schedule_dates.dart';
import 'widgets/schedule_calendar.dart';
import 'add_shift_page.dart';

export 'add_shift_page.dart';
part 'widgets/day_schedule_card.dart';

enum _DayMenuAction { editShifts, deleteShifts }

class SchedulePage extends ConsumerStatefulWidget {
  final void Function(String room)? onOpenRoom;

  const SchedulePage({super.key, this.onOpenRoom});

  @override
  ConsumerState<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends ConsumerState<SchedulePage>
    with WidgetsBindingObserver {
  DateTime _selectedDate = ScheduleDates.dateOnly(DateTime.now());
  bool _monthView = false;
  bool _showAllWeek = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
    }
  }

  String _dayLabel(String key) {
    final date = ScheduleDates.fromKey(key);

    if (date == null) return key;

    return ScheduleDates.dayLabel(date);
  }

  void _navigate(int direction) {
    setState(() {
      _selectedDate = _monthView
          ? ScheduleDates.changeMonth(_selectedDate, direction)
          : ScheduleDates.addDays(_selectedDate, direction * 7);
    });
  }

  Future<void> _refreshReminders() async {
    if (!mounted || !ref.read(reminderSettingsProvider).reminder) {
      return;
    }

    try {
      await ref
          .read(reminderSettingsProvider.notifier)
          .refreshCleaningReminders();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Shift saved, but reminders could not be updated.'),
        ),
      );
    }
  }

  Map<String, List<CleaningTask>> _currentTasksByRoom(HomeGroup group) {
    return ref.read(cleaningTasksProvider)[group] ??
        <String, List<CleaningTask>>{};
  }

  List<GroupMember> _currentMembers(HomeGroup group) {
    return ref.read(groupMembersProvider)[group.id] ?? const <GroupMember>[];
  }

  bool _shiftDataReady(HomeGroup group) {
    final membersLoaded = ref.read(groupMembersProvider).containsKey(group.id);
    final roomsLoaded = ref.read(cleaningTasksProvider).containsKey(group);
    final calendarLoaded =
        ref.read(calendarScheduleProvider)[group.id]?.asData != null;

    if (membersLoaded && roomsLoaded && calendarLoaded) return true;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Loading calendar, rooms and roommates. Try again.'),
      ),
    );

    return false;
  }

  void _checkExpectedShift(
    HomeGroup group,
    String day,
    int index,
    CleaningShift expected,
  ) {
    final schedule = ref
        .read(calendarScheduleProvider)[group.id]
        ?.asData
        ?.value;
    final shifts = schedule?[day];

    if (shifts == null || index < 0 || index >= shifts.length) {
      throw StateError('Shift no longer available.');
    }

    final current = shifts[index].toJson();
    final previous = expected.toJson();

    if (current.entries.any((entry) => previous[entry.key] != entry.value)) {
      throw StateError('Shift changed. Please try again.');
    }
  }

  Future<void> _saveChange(Future<void> Function() change) async {
    try {
      await change();
    } catch (error) {
      debugPrint('Calendar update error: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to save shift. Check the calendar and retry.'),
        ),
      );

      return;
    }

    if (mounted) {
      await _refreshReminders();
    }
  }

  Future<void> addShift(String day) async {
    final group = ref.read(homeGroupsProvider).activeGroup;

    if (group == null || !_shiftDataReady(group)) return;

    final newShift = await Navigator.of(context).push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(
          day: _dayLabel(day),
          tasksByRoom: _currentTasksByRoom(group),
          members: _currentMembers(group),
        ),
      ),
    );

    if (!mounted || newShift == null) return;

    await _saveChange(() {
      return ref
          .read(calendarScheduleProvider.notifier)
          .addShift(group, day, newShift);
    });
  }

  Future<void> _editShift(
    HomeGroup group,
    String day,
    int shiftIndex,
    CleaningShift existingShift,
  ) async {
    if (!_shiftDataReady(group)) return;

    final updatedShift = await Navigator.of(context).push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(
          day: _dayLabel(day),
          tasksByRoom: _currentTasksByRoom(group),
          members: _currentMembers(group),
          initialShift: existingShift,
        ),
      ),
    );

    if (!mounted || updatedShift == null) return;

    await _saveChange(() {
      _checkExpectedShift(group, day, shiftIndex, existingShift);

      return ref
          .read(calendarScheduleProvider.notifier)
          .updateShift(group, day, shiftIndex, updatedShift);
    });
  }

  Future<void> _deleteShift(
    HomeGroup group,
    String day,
    int shiftIndex,
    CleaningShift existingShift,
  ) async {
    await _saveChange(() {
      _checkExpectedShift(group, day, shiftIndex, existingShift);

      return ref
          .read(calendarScheduleProvider.notifier)
          .deleteShift(group, day, shiftIndex);
    });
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
            final scheduleMap =
                sheetRef
                    .watch(calendarScheduleProvider)[activeGroup.id]
                    ?.asData
                    ?.value ??
                <String, List<CleaningShift>>{};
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
                          ? 'Delete shifts — ${_dayLabel(dayName)}'
                          : 'Edit shifts — ${_dayLabel(dayName)}',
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
                                      activeGroup,
                                      dayName,
                                      index,
                                      shift,
                                    );
                                  } else {
                                    Navigator.of(sheetContext).pop();
                                    await _editShift(
                                      activeGroup,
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

  Widget _shell(Widget body) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Schedule'),
      ),
      body: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final schedules = ref.watch(calendarScheduleProvider);

    ref.watch(groupMembersProvider);
    ref.watch(cleaningTasksProvider);

    if (activeGroup == null) {
      return _shell(const Center(child: Text('Select a home group first.')));
    }

    final calendar = schedules[activeGroup.id];

    if (calendar?.hasError == true) {
      return _shell(
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Unable to load the calendar.'),
              TextButton(
                onPressed: () => ref.invalidate(calendarScheduleProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final shiftsByDate = calendar?.asData?.value;

    if (shiftsByDate == null) {
      return _shell(const Center(child: CircularProgressIndicator()));
    }

    final today = ScheduleDates.dateOnly(DateTime.now());

    final datesToDisplay = !_monthView && _showAllWeek
        ? ScheduleDates.weekDays(_selectedDate)
        : [_selectedDate];

    return _shell(
      ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          ScheduleCalendar(
            selectedDate: _selectedDate,
            today: today,
            monthView: _monthView,
            shiftsByDate: shiftsByDate,
            onNavigate: _navigate,
            onDateSelected: (date) {
              setState(() {
                _selectedDate = date;
                _showAllWeek = false;
              });
            },
            onViewChanged: (month) {
              setState(() {
                _monthView = month;
                _showAllWeek = false;
              });
            },
            onToday: () {
              setState(() {
                _selectedDate = ScheduleDates.dateOnly(DateTime.now());
                _showAllWeek = false;
              });
            },
          ),
          if (!_monthView)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show all week'),
              value: _showAllWeek,
              onChanged: (value) {
                setState(() => _showAllWeek = value);
              },
            ),
          const SizedBox(height: 12),
          for (final date in datesToDisplay) ...[
            _buildDayCard(
              activeGroup,
              date,
              today,
              shiftsByDate[ScheduleDates.key(date)] ?? const <CleaningShift>[],
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }

  Widget _buildDayCard(
    HomeGroup group,
    DateTime date,
    DateTime today,
    List<CleaningShift> shifts,
  ) {
    final day = ScheduleDates.key(date);

    return _DayScheduleCard(
      dayName: ScheduleDates.dayLabel(date),
      isToday: ScheduleDates.sameDay(date, today),
      shifts: shifts,
      onToggleShift: (index, value) {
        return _saveChange(() {
          _checkExpectedShift(group, day, index, shifts[index]);

          return ref
              .read(calendarScheduleProvider.notifier)
              .setShiftCompleted(group, day, index, value);
        });
      },
      onOpenRoom: widget.onOpenRoom,
      onAddShift: () => addShift(day),
      onMenuSelected: (action) {
        _manageShiftsModal(
          group,
          day,
          deleteMode: action == _DayMenuAction.deleteShifts,
        );
      },
    );
  }
}
