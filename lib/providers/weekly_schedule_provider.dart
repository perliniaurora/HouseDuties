import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/group_data.dart';
import '../models/home_group.dart';
import '../models/cleaning_shift.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';

// WEEKLY SCHEDULE NOTIFIER (sincronizzato per gruppo attivo + reset settimanale)
class WeeklyScheduleNotifier extends Notifier<GroupScheduleMap> {
  static String currentWeekKey([DateTime? now]) {
    final current = now ?? DateTime.now();
    final monday = DateTime(
      current.year,
      current.month,
      current.day,
    ).subtract(Duration(days: current.weekday - 1));

    final y = monday.year.toString().padLeft(4, '0');
    final m = monday.month.toString().padLeft(2, '0');
    final d = monday.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  final Set<String> _resettingGroups = <String>{};

  bool _scheduleHasCompletedShifts(WeeklyShiftsMap schedule) {
    for (final shifts in schedule.values) {
      for (final shift in shifts) {
        if (shift.isCompleted) return true;
      }
    }
    return false;
  }

  WeeklyShiftsMap _resetCompletedShifts(WeeklyShiftsMap schedule) {
    return {
      for (final entry in schedule.entries)
        entry.key: [
          for (final shift in entry.value)
            shift.copyWith(isCompleted: false),
        ],
    };
  }

  Future<void> _maybeResetForNewWeek(
    HomeGroup group,
    WeeklyShiftsMap schedule,
  ) async {
    if (group.id.isEmpty) return;

    final storage = ref.read(storageProvider);
    final weekKey = currentWeekKey();
    final storageKey = 'weeklyScheduleLastWeek_${group.id}';
    final lastWeek = storage.read(storageKey) as String?;

    if (lastWeek == null) {
      await storage.write(storageKey, weekKey);
      return;
    }

    if (lastWeek == weekKey) {
      return;
    }

    await storage.write(storageKey, weekKey);

    if (!_scheduleHasCompletedShifts(schedule)) {
      return;
    }

    if (_resettingGroups.contains(group.id)) {
      return;
    }

    _resettingGroups.add(group.id);
    try {
      final resetSchedule = _resetCompletedShifts(schedule);
      state = {
        ...state,
        group: resetSchedule,
      };
      await ref.read(syncServiceProvider).updateWeeklySchedule(
            group.id,
            resetSchedule,
          );
    } finally {
      _resettingGroups.remove(group.id);
    }
  }

  Future<void> checkWeekRollover() async {
    final groups = ref.read(homeGroupsProvider).groups;
    for (final group in groups) {
      if (group.id.isEmpty) continue;
      final currentSchedule = state[group];
      if (currentSchedule != null) {
        await _maybeResetForNewWeek(group, currentSchedule);
      } else {
        final storage = ref.read(storageProvider);
        await storage.write(
          'weeklyScheduleLastWeek_${group.id}',
          currentWeekKey(),
        );
      }
    }
  }

  @override
  GroupScheduleMap build() {
    ref.watch(homeGroupsProvider.select((value) {
      final ids = value.groups
          .map((group) => group.id)
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();

      return ids.join(',');
    }));

    final groups = ref.read(homeGroupsProvider).groups;
    final sync = ref.watch(syncServiceProvider);

    final subscriptions =
        <StreamSubscription<WeeklyShiftsMap>>[];

    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final subscription =
          sync.watchWeeklySchedule(group.id).listen(
        (schedule) {
          if (disposed) return;

          state = {
            ...state,
            group: schedule,
          };

          unawaited(_maybeResetForNewWeek(group, schedule));
        },
        onError: (Object error, StackTrace stackTrace) {
          if (disposed) return;
          debugPrint('Weekly schedule sync error: $error');
        },
      );

      subscriptions.add(subscription);
    }

    ref.onDispose(() {
      disposed = true;

      for (final subscription in subscriptions) {
        unawaited(subscription.cancel());
      }
    });

    return {};
  }

  WeeklyShiftsMap shiftsFor(HomeGroup group) {
    return state[group] ?? initialWeeklySchedule();
  }

  Future<void> addShift(
    HomeGroup group,
    String day,
    CleaningShift shift,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null) return;

    final updated = {
      ...schedule,
      day: [...shifts, shift],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

  Future<void> setShiftCompleted(
    HomeGroup group,
    String day,
    int shiftIndex,
    bool isCompleted,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts);
    updatedShifts[shiftIndex] = shifts[shiftIndex].copyWith(
      isCompleted: isCompleted,
    );

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

  Future<void> updateShift(
    HomeGroup group,
    String day,
    int shiftIndex,
    CleaningShift updatedShift,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts);
    updatedShifts[shiftIndex] = updatedShift;

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

  Future<void> deleteShift(
    HomeGroup group,
    String day,
    int shiftIndex,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts)
      ..removeAt(shiftIndex);

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }
}

final weeklyScheduleProvider =
    NotifierProvider<WeeklyScheduleNotifier, GroupScheduleMap>(
  WeeklyScheduleNotifier.new,
);
