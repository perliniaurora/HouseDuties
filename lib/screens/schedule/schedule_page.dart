


import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../constants/design_tokens.dart';
import '../../providers.dart';
import '../../providers/group_absences_provider.dart';
import '../../utils/schedule_dates.dart';
import '../../utils/shift_generator.dart';
import 'dialogs/absences_dialog.dart';
import 'dialogs/generate_shifts_dialog.dart';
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
  bool _generatingShifts = false;

  final Set<String> _pendingRemovedAbsences = <String>{};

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

  String _absenceToken(String dayKey, String uid) => '$dayKey|${uid.trim()}';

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

  Map<String, Set<String>> _currentAbsences() {
    final raw =
        ref.read(groupAbsencesProvider).asData?.value ??
        const <String, Set<String>>{};

    if (_pendingRemovedAbsences.isEmpty) return raw;

    final filtered = <String, Set<String>>{};
    for (final entry in raw.entries) {
      final dayKey = entry.key;
      final remaining = <String>{
        for (final uid in entry.value)
          if (!_pendingRemovedAbsences.contains(_absenceToken(dayKey, uid)))
            uid,
      };
      if (remaining.isNotEmpty) {
        filtered[dayKey] = remaining;
      }
    }
    return filtered;
  }

  List<String> _absentNamesForDay(
    HomeGroup group,
    String dayKey,
    Map<String, Set<String>> absencesByDate,
  ) {
    final absentUids = absencesByDate[dayKey];
    if (absentUids == null || absentUids.isEmpty) {
      return const <String>[];
    }

    final members = _currentMembers(group);
    final nameByUid = <String, String>{
      for (final m in members) m.uid.trim(): m.name.trim(),
    };

    final labels = <String>[];
    for (final rawUid in absentUids) {
      final uid = rawUid.trim();
      if (uid.isEmpty) continue;
      final name = nameByUid[uid];
      labels.add((name != null && name.isNotEmpty) ? name : uid);
    }

    labels.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return labels;
  }

  String _formatAbsenceSentence(DateTime date, List<String> names) {
    String formattedDate;
    try {
      formattedDate = DateFormat('MMMM d', 'en_US').format(date);
    } catch (_) {
      formattedDate = '${date.month}/${date.day}';
    }

    if (names.length == 1) {
      return 'On $formattedDate, ${names.first} is absent';
    }
    final last = names.last;
    final head = names.sublist(0, names.length - 1).join(', ');
    return 'On $formattedDate, $head and $last are absent';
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

  Future<bool> _saveChange(Future<void> Function() change) async {
    try {
      await change();
    } catch (error) {
      debugPrint('Calendar update error: $error');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to save shift. Check the calendar and retry.'),
          ),
        );
      }

      return false;
    }

    if (mounted) {
      await _refreshReminders();
    }
    return true;
  }

  List<String> _targetDateKeys(ShiftGenerationScope scope) {
    final today = ScheduleDates.dateOnly(DateTime.now());

    final dates = switch (scope) {
      ShiftGenerationScope.currentWeek => ScheduleDates.weekDays(_selectedDate)
          .where((d) => !d.isBefore(today))
          .toList(),
      ShiftGenerationScope.remainingMonth => [
        for (
          var day = today.day;
          day <= DateTime(today.year, today.month + 1, 0).day;
          day++
        )
          DateTime(today.year, today.month, day),
      ],
    };

    return [for (final d in dates) ScheduleDates.key(d)];
  }

  List<String> _rangeDateKeys(DateTime start, DateTime end) {
    final keys = <String>[];
    for (
      var d = ScheduleDates.dateOnly(start);
      !d.isAfter(ScheduleDates.dateOnly(end));
      d = ScheduleDates.addDays(d, 1)
    ) {
      keys.add(ScheduleDates.key(d));
    }
    return keys;
  }

  Future<void> _openAbsencesDialog(HomeGroup group) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to manage absences.')),
      );
      return;
    }

    final absences = _currentAbsences();
    final sync = ref.read(syncServiceProvider);

    await showDialog<void>(
      context: context,
      builder: (_) => AbsencesDialog(
        currentUid: uid,
        absencesByDate: absences,
        initialDate: _selectedDate,
        onAddRange: (start, end) async {
          await sync.setAbsenceRange(
            groupId: group.id,
            uid: uid,
            dateKeys: _rangeDateKeys(start, end),
          );
        },
        onRemoveOwnDate: (dateKey) async {
          await sync.removeAbsenceDate(
            groupId: group.id,
            uid: uid,
            dateKey: dateKey,
          );
        },
        onSaveChanges: (start, end, removedDateKeys) async {
          final tokens = <String>{
            for (final key in removedDateKeys) _absenceToken(key, uid),
          };
          setState(() => _pendingRemovedAbsences.addAll(tokens));

          try {
            for (final key in removedDateKeys) {
              await sync.removeAbsenceDate(
                groupId: group.id,
                uid: uid,
                dateKey: key,
              );
            }

            if (start != null && end != null) {
              final keys = _rangeDateKeys(start, end);
              if (keys.isNotEmpty) {
                await sync.setAbsenceRange(
                  groupId: group.id,
                  uid: uid,
                  dateKeys: keys,
                );
              }
            }
          } catch (_) {
            if (mounted) {
              setState(() => _pendingRemovedAbsences.removeAll(tokens));
            }
            rethrow;
          }
        },
      ),
    );

    if (mounted) {
      ref.invalidate(groupAbsencesProvider);
      await ref.read(groupAbsencesProvider.future);
    }
  }

  Future<void> _generateShifts(HomeGroup group) async {
    if (_generatingShifts || !_shiftDataReady(group)) return;

    final members = ShiftGenerator.realRoommates(_currentMembers(group));
    final rooms = _currentTasksByRoom(group).keys.toList();
    final absences = _currentAbsences();

    if (members.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No real roommates in this group to assign shifts to.'),
        ),
      );
      return;
    }

    if (rooms.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one room in Cleaning Tasks first.'),
        ),
      );
      return;
    }

    final config = await showDialog<ShiftGenerationConfig>(
      context: context,
      builder: (_) => GenerateShiftsDialog(
        initialScope: _monthView
            ? ShiftGenerationScope.remainingMonth
            : ShiftGenerationScope.currentWeek,
        roommateCount: members.length,
        roomCount: rooms.length,
      ),
    );

    if (!mounted || config == null) return;

    setState(() => _generatingShifts = true);

    try {
      final added = await ref
          .read(calendarScheduleProvider.notifier)
          .generateAndSaveShifts(
            group,
            dateKeys: _targetDateKeys(config.scope),
            rooms: rooms,
            members: members,
            config: ShiftGenerationConfig(
              scope: config.scope,
              shiftsPerDay: config.shiftsPerDay,
              skipDaysWithShifts: config.skipDaysWithShifts,
              absencesByDate: absences,
            ),
          );

      if (!mounted) return;

      if (added == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No new shifts needed to be added.')),
        );
        return;
      }

      await _refreshReminders();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Generated $added cleaning shifts.')),
      );
    } catch (error) {
      debugPrint('Auto-generate shifts error: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not generate shifts. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _generatingShifts = false);
      }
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

  Future<bool> _deleteShift(
    HomeGroup group,
    String day,
    int shiftIndex,
    CleaningShift existingShift,
  ) async {
    return _saveChange(() {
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
                        padding: const EdgeInsets.symmetric(vertical: 20),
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
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (dialogContext) => AlertDialog(
                                        title: const Text('Delete shift?'),
                                        content: Text(
                                          'Do you want to delete the shift for ${shift.room} assigned to ${shift.assignedTo}?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.of(
                                              dialogContext,
                                            ).pop(false),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.of(
                                              dialogContext,
                                            ).pop(true),
                                            child: const Text('Delete'),
                                          ),
                                        ],
                                      ),
                                    );

                                    if (confirmed != true || !mounted) return;

                                    final deleted = await _deleteShift(
                                      activeGroup,
                                      dayName,
                                      index,
                                      shift,
                                    );

                                    if (deleted && sheetContext.mounted) {
                                      Navigator.of(sheetContext).pop();
                                    }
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

  Widget _buildDayAbsenceBanner(
    DateTime date,
    List<String> absentNames,
  ) {
    if (absentNames.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.secondary.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.event_busy_outlined,
            size: 18,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _formatAbsenceSentence(date, absentNames),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(groupAbsencesProvider, (_, next) {
      final serverMap = next.asData?.value;
      if (serverMap == null || _pendingRemovedAbsences.isEmpty) return;

      setState(() {
        _pendingRemovedAbsences.removeWhere((token) {
          final parts = token.split('|');
          if (parts.length != 2) return true;
          final dayKey = parts[0];
          final uid = parts[1];
          return !(serverMap[dayKey]?.contains(uid) ?? false);
        });
      });
    });

    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final schedules = ref.watch(calendarScheduleProvider);

    ref.watch(groupMembersProvider);
    ref.watch(cleaningTasksProvider);
    ref.watch(groupAbsencesProvider);
    final absencesByDate = _currentAbsences();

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
      Column(
        children: [
          if (_generatingShifts) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _generatingShifts
                            ? null
                            : () => _generateShifts(activeGroup),
                        icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                        label: const Text('Auto-generate'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Theme.of(context).cardColor,
                          foregroundColor: Theme.of(context).colorScheme.primary,
                          side: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _generatingShifts
                          ? null
                          : () => _openAbsencesDialog(activeGroup),
                      icon: const Icon(Icons.event_busy_outlined, size: 18),
                      label: const Text('Absences'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Theme.of(context).cardColor,
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        side: BorderSide(color: Theme.of(context).dividerColor),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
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
                  () {
                    final dayKey = ScheduleDates.key(date);
                    return _buildDayAbsenceBanner(
                      date,
                      _absentNamesForDay(activeGroup, dayKey, absencesByDate),
                    );
                  }(),
                  _buildDayCard(
                    activeGroup,
                    date,
                    today,
                    shiftsByDate[ScheduleDates.key(date)] ??
                        const <CleaningShift>[],
                  ),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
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