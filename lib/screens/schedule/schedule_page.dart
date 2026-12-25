import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:intl/intl.dart';

import '../../widgets/adaptive_layout.dart';

import '../../constants/design_tokens.dart';
import '../../providers.dart';
import '../../models/shift_exchange.dart';
import '../../providers/shift_exchange_provider.dart';
import '../../providers/holidays_provider.dart';
import '../../services/holiday_api.dart';
import '../../utils/shift_exchange_logic.dart';
import '../../utils/absence_shift_adjustment.dart';
import '../../utils/calendar_member_colors.dart';
import '../../utils/group_profile_data.dart';
import '../../utils/schedule_dates.dart';
import '../../utils/shift_generator.dart';
import 'dialogs/absences_dialog.dart';
import 'dialogs/generate_shifts_dialog.dart';
import 'dialogs/request_exchange_dialog.dart';
import 'widgets/schedule_calendar.dart';
import 'widgets/calendar_color_dot.dart';
import 'widgets/holiday_banner.dart';
import 'add_shift_page.dart';

export 'add_shift_page.dart';
part 'widgets/day_schedule_card.dart';

enum _DayMenuAction { editShifts, deleteShifts }

enum _OwnShiftAction { edit, exchange, delete }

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
  bool _requestingExchange = false;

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

  List<GroupMember> _currentMembers(HomeGroup group) =>
      ref
          .read(calendarGroupDataForGroupProvider(group.id))
          .asData
          ?.value
          .members ??
      const <GroupMember>[];

  Map<String, Set<String>> _currentAbsences(HomeGroup group) =>
      ref
          .read(calendarGroupDataForGroupProvider(group.id))
          .asData
          ?.value
          .absences ??
      const <String, Set<String>>{};

  bool _isActive(HomeGroup group) =>
      mounted &&
      ref.read(homeGroupsProvider).activeGroup?.id == group.id &&
      ref.read(homeGroupsProvider).syncStatus == GroupSyncStatus.ready;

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
    final membersLoaded =
        ref.read(calendarGroupDataForGroupProvider(group.id)).asData != null;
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

    if (current.length != previous.length ||
        current.entries.any((entry) => previous[entry.key] != entry.value)) {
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
          SnackBar(
            content: Text(
              error is AbsentShiftAssignmentException ||
                      error is InvalidShiftAssignmentException
                  ? error.toString()
                  : error is StateError
                  ? error.message.toString()
                  : 'Unable to save shift. Check the calendar and retry.',
            ),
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
    if (!_isActive(group)) return;
    final uid = ref.read(currentUserIdProvider);
    if (uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to manage absences.')),
      );
      return;
    }

    final absences = _currentAbsences(group);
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
          if (!_isActive(group)) {
            throw StateError('The active group changed. Reopen Absences.');
          }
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
        },
      ),
    );
    // The calendar stream includes absences and assignments in the same
    // snapshot. Do not mask removals locally or reload a different group.
  }

  Future<void> _generateShifts(HomeGroup group) async {
    if (_generatingShifts || !_shiftDataReady(group)) return;

    final members = ShiftGenerator.realRoommates(_currentMembers(group));
    final rooms = _currentTasksByRoom(group).keys.toList();
    final selectedDate = _selectedDate;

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
        const SnackBar(content: Text('Add at least one room in Tasks first.')),
      );
      return;
    }

    final config = await showDialog<ShiftGenerationConfig>(
      context: context,
      builder: (_) => GenerateShiftsDialog(
        initialScope: _monthView
            ? ShiftGenerationScope.month
            : ShiftGenerationScope.week,
        roommateCount: members.length,
        rooms: rooms,
        selectedDate: selectedDate,
      ),
    );

    if (!_isActive(group) || config == null) return;

    setState(() => _generatingShifts = true);

    try {
      final result = await ref
          .read(calendarScheduleProvider.notifier)
          .generateAndSaveShifts(
            group,
            selectedDate: selectedDate,
            config: config,
          );

      if (!mounted) return;

      if (result.addedCount > 0) await _refreshReminders();

      if (!mounted) return;
      final missing = result.missingByRoom.entries
          .map((entry) => '${entry.key}: ${entry.value}')
          .join(', ');
      final message = result.addedCount == 0
          ? 'No new shifts added.'
          : 'Generated ${result.addedCount} cleaning shifts.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            missing.isEmpty
                ? (result.addedCount == 0
                      ? 'Frequencies already met.'
                      : message)
                : '$message Could not schedule remaining shifts: $missing.',
          ),
          duration: Duration(seconds: missing.isEmpty ? 4 : 8),
        ),
      );
    } catch (error) {
      debugPrint('Auto-generate shifts error: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is HolidayException
                ? 'Italian holidays unavailable. No shifts generated. Retry or turn off holiday avoidance.'
                : 'Could not generate shifts. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _generatingShifts = false);
      }
    }
  }

  Future<void> _requestExchange(HomeGroup group, ExchangeSlot offered) async {
    if (_requestingExchange) return;

    final uid = ref.read(currentUserIdProvider);
    final today = DateTime.now();
    if (!ShiftExchangeLogic.canOffer(offered, uid, today)) return;

    final schedule = ref
        .read(calendarScheduleProvider)[group.id]
        ?.asData
        ?.value;
    if (schedule == null) return;

    final memberUids = {
      for (final member in ShiftGenerator.realRoommates(_currentMembers(group)))
        member.uid,
    };
    final absences = _currentAbsences(group);
    final candidates = <ExchangeSlot>[];
    for (final entry in schedule.entries) {
      for (var index = 0; index < entry.value.length; index++) {
        final slot = ExchangeSlot(
          day: entry.key,
          index: index,
          shift: entry.value[index],
        );
        final other = slot.shift.assignedToUid;
        if (other != uid &&
            memberUids.contains(other) &&
            ShiftExchangeLogic.canOffer(slot, other, today) &&
            ShiftExchangeLogic.available(offered, slot, absences)) {
          candidates.add(slot);
        }
      }
    }
    candidates.sort((a, b) => a.day.compareTo(b.day));
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No eligible future shifts to exchange with a roommate.',
          ),
        ),
      );
      return;
    }

    setState(() => _requestingExchange = true);
    try {
      final selected = await showDialog<ExchangeSlot>(
        context: context,
        builder: (_) => RequestExchangeDialog(
          offered: offered,
          candidates: candidates,
          members: _currentMembers(group),
        ),
      );
      if (!_isActive(group) || selected == null) return;
      await ref
          .read(shiftExchangeServiceProvider)
          .requestExchange(group.id, offered: offered, requested: selected);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shift exchange request sent.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ShiftExchangeException
                ? error.message
                : 'Could not send the request. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _requestingExchange = false);
    }
  }

  Future<void> _ownShiftAction(
    HomeGroup group,
    String day,
    int index,
    CleaningShift shift,
    _OwnShiftAction action,
  ) async {
    switch (action) {
      case _OwnShiftAction.edit:
        await _editShift(group, day, index, shift);
        break;
      case _OwnShiftAction.exchange:
        await _requestExchange(
          group,
          ExchangeSlot(day: day, index: index, shift: shift),
        );
        break;
      case _OwnShiftAction.delete:
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete shift?'),
            content: Text('Delete the shift for ${shift.room}?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (mounted && confirmed == true) {
          await _deleteShift(group, day, index, shift);
        }
        break;
    }
  }

  Future<List<GroupMember>?> _availableMembersForDay(
    HomeGroup group,
    String day, {
    CleaningShift? existingShift,
  }) async {
    if (!_isActive(group)) return null;
    try {
      final absences = await ref
          .read(syncServiceProvider)
          .fetchAbsencesOnce(group.id);
      if (!mounted) return null;
      final absent = absences[day] ?? const <String>{};
      final members = ShiftGenerator.realRoommates(_currentMembers(group));
      final completedOwner = existingShift != null && existingShift.isCompleted
          ? AbsenceShiftAdjustment.ownerOf(existingShift, members)
          : null;
      return [
        for (final member in members)
          if (!absent.contains(member.uid) || member.uid == completedOwner)
            member,
      ];
    } catch (error) {
      debugPrint('Availability lookup failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load roommate availability. Try again.'),
          ),
        );
      }
      return null;
    }
  }

  Future<void> addShift(String day) async {
    final group = ref.read(homeGroupsProvider).activeGroup;

    if (group == null || !_shiftDataReady(group)) return;
    final members = await _availableMembersForDay(group, day);
    if (!mounted || !_isActive(group) || members == null) return;

    final newShift = await Navigator.of(context).push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(
          day: _dayLabel(day),
          dateKey: day,
          tasksByRoom: _currentTasksByRoom(group),
          members: members,
          allMembers: _currentMembers(group),
        ),
      ),
    );

    if (!_isActive(group) || newShift == null) return;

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
    final members = await _availableMembersForDay(
      group,
      day,
      existingShift: existingShift,
    );
    if (!mounted || !_isActive(group) || members == null) return;

    final updatedShift = await Navigator.of(context).push<CleaningShift>(
      MaterialPageRoute(
        builder: (context) => AddShiftPage(
          day: _dayLabel(day),
          dateKey: day,
          tasksByRoom: _currentTasksByRoom(group),
          members: members,
          allMembers: _currentMembers(group),
          initialShift: existingShift,
        ),
      ),
    );

    if (!_isActive(group) || updatedShift == null) return;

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
            final group = sheetRef.watch(homeGroupsProvider);
            if (group.activeGroup?.id != activeGroup.id ||
                group.syncStatus != GroupSyncStatus.ready) {
              return const SafeArea(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('The active group changed. Close this panel.'),
                ),
              );
            }
            final calendar = sheetRef.watch(
              calendarGroupDataForGroupProvider(activeGroup.id),
            );
            final snapshot = calendar.asData?.value;
            if (snapshot == null || calendar.isLoading || calendar.hasError) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: TextButton(
                    onPressed: () => sheetRef.invalidate(
                      calendarGroupDataForGroupProvider(activeGroup.id),
                    ),
                    child: Text(
                      calendar.hasError
                          ? 'Could not load shifts. Retry'
                          : 'Loading shifts…',
                    ),
                  ),
                ),
              );
            }
            final shifts = snapshot.shifts[dayName] ?? const <CleaningShift>[];
            final members = snapshot.members;
            String nameFor(CleaningShift shift) => GroupProfileData.displayName(
              shift.assignedToUid,
              shift.assigneeLabel,
              members,
            );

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
                                    ? nameFor(shift)
                                    : '${nameFor(shift)} - ${shift.task}',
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
                                          'Do you want to delete the shift for ${shift.room} assigned to ${nameFor(shift)}?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(dialogContext)
                                                    .pop(false),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.of(dialogContext)
                                                    .pop(true),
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

  Widget _buildDayAbsenceBanner(DateTime date, List<String> absentNames) {
    if (absentNames.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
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

  Widget _buildShowAllWeekSwitch(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final activeThumb = scheme.onPrimary;
    final activeTrack = scheme.primary;
    final inactiveThumb = scheme.onSurfaceVariant;
    final inactiveTrack = scheme.surfaceContainerHighest;
    final inactiveOutline = scheme.outline;

    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Show all week'),
      value: _showAllWeek,
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return activeThumb;
        return inactiveThumb;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return activeTrack;
        return inactiveTrack;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return Colors.transparent;
        }
        return inactiveOutline;
      }),
      onChanged: (value) {
        setState(() => _showAllWeek = value);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    // Keep the command/reminder notifier alive; the screen consumes the
    // underlying snapshot directly so its colours cannot mix revisions.
    ref.watch(calendarScheduleProvider);
    ref.watch(cleaningTasksProvider);

    if (activeGroup == null) {
      return _shell(const Center(child: Text('Select a home group first.')));
    }

    final calendar = ref.watch(
      calendarGroupDataForGroupProvider(activeGroup.id),
    );

    if (calendar.hasError) {
      return _shell(
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Unable to load the calendar.'),
              TextButton(
                onPressed: () => ref.invalidate(
                  calendarGroupDataForGroupProvider(activeGroup.id),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final snapshot = calendar.asData?.value;

    if (snapshot == null || calendar.isLoading) {
      return _shell(const Center(child: CircularProgressIndicator()));
    }

    final shiftsByDate = snapshot.shifts;
    final absencesByDate = snapshot.absences;
    final members = snapshot.members;
    final colors = CalendarMemberColors.forMembers(
      members,
      Theme.of(context).brightness,
    );
    final today = ScheduleDates.dateOnly(DateTime.now());

    final visibleDates = _monthView
        ? ScheduleDates.monthDays(_selectedDate)
        : ScheduleDates.weekDays(_selectedDate);
    final holidayYears = visibleDates.map((date) => date.year).toSet();
    final holidayStates = {
      for (final year in holidayYears)
        year: ref.watch(italianHolidaysProvider(year)),
    };
    final holidays = <String, String>{
      for (final state in holidayStates.values)
        if (state.asData != null) ...state.asData!.value,
    };
    final holidayError = holidayStates.values.any((state) => state.hasError);
    final holidayLoading = holidayStates.values.any((state) => state.isLoading);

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
                AdaptivePanes(
                  stackedGap: 12,
                  first: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ScheduleCalendar(
                        selectedDate: _selectedDate,
                        today: today,
                        monthView: _monthView,
                        shiftsByDate: shiftsByDate,
                        members: members,
                        absencesByDate: absencesByDate,
                        holidays: holidays,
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
                            _selectedDate = ScheduleDates.dateOnly(
                              DateTime.now(),
                            );
                            _showAllWeek = false;
                          });
                        },
                      ),
                      if (holidayError)
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Italian holidays unavailable.'),
                            ),
                            TextButton(
                              onPressed: () {
                                for (final year in holidayYears) {
                                  ref.invalidate(italianHolidaysProvider(year));
                                }
                              },
                              child: const Text('Retry'),
                            ),
                          ],
                        )
                      else if (holidayLoading)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text('Loading Italian public holidays…'),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _generatingShifts
                                  ? null
                                  : () => _generateShifts(activeGroup),
                              icon: const Icon(
                                Icons.auto_awesome_outlined,
                                size: 18,
                              ),
                              label: const Text('Auto-generate'),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Theme.of(context).cardColor,
                                foregroundColor: Theme.of(context)
                                    .colorScheme
                                    .primary,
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
                            icon: const Icon(
                              Icons.event_busy_outlined,
                              size: 18,
                            ),
                            label: const Text('Absences'),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .secondaryContainer,
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .onSecondaryContainer,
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
                        ],
                      ),
                      if (!_monthView) _buildShowAllWeekSwitch(context),
                    ],
                  ),
                  second: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final date in datesToDisplay) ...[
                        if (holidays.containsKey(ScheduleDates.key(date)))
                          HolidayBanner(
                            holidayName: holidays[ScheduleDates.key(date)],
                          ),
                        () {
                          final dayKey = ScheduleDates.key(date);
                          return _buildDayAbsenceBanner(
                            date,
                            _absentNamesForDay(
                              activeGroup,
                              dayKey,
                              absencesByDate,
                            ),
                          );
                        }(),
                        _buildDayCard(
                          activeGroup,
                          date,
                          today,
                          shiftsByDate[ScheduleDates.key(date)] ??
                              const <CleaningShift>[],
                          members: members,
                          colors: colors,
                          absent:
                              absencesByDate[ScheduleDates.key(date)] ??
                              const <String>{},
                        ),
                        const SizedBox(height: 14),
                      ],
                    ],
                  ),
                ),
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
    List<CleaningShift> shifts, {
    required List<GroupMember> members,
    required Map<String, Color> colors,
    required Set<String> absent,
  }) {
    final day = ScheduleDates.key(date);

    return _DayScheduleCard(
      assignmentMarkers: [
        for (final shift in shifts)
          CalendarMemberColors.markerForShift(
            shift: shift,
            members: members,
            colors: colors,
            absent: absent,
            neutral: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
      ],
      dayName: ScheduleDates.dayLabel(date),
      isToday: ScheduleDates.sameDay(date, today),
      // These copies are for display only. All callbacks still use the
      // original shifts to preserve transactional exchange validation.
      shifts: [
        for (final shift in shifts)
          shift.copyWith(
            assignedTo: GroupProfileData.displayName(
              shift.assignedToUid,
              shift.assignedTo,
              members,
            ),
            exchangeRevision: shift.exchangeRevision,
          ),
      ],
      onToggleShift: (index, value) {
        return _saveChange(() {
          _checkExpectedShift(group, day, index, shifts[index]);

          return ref
              .read(calendarScheduleProvider.notifier)
              .setShiftCompleted(group, day, index, value);
        });
      },
      onOpenRoom: widget.onOpenRoom,
      canRequestExchange: (index) =>
          !_requestingExchange &&
          ShiftExchangeLogic.canOffer(
            ExchangeSlot(day: day, index: index, shift: shifts[index]),
            ref.read(currentUserIdProvider),
            today,
          ),
      onOwnShiftAction: (index, action) =>
          _ownShiftAction(group, day, index, shifts[index], action),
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
