import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/calendar_schedule.dart';
import '../models/cleaning_shift.dart';
import '../models/home_group.dart';
import '../models/home_groups_state.dart';
import '../utils/schedule_dates.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';

import '../models/group_member.dart';
import '../utils/shift_generator.dart';

typedef CalendarSchedulesState = Map<String, AsyncValue<DatedShiftsMap>>;

class CalendarScheduleNotifier extends Notifier<CalendarSchedulesState> {
  @override
  CalendarSchedulesState build() {
    ref.watch(
      homeGroupsProvider.select((value) {
        if (value.syncStatus != GroupSyncStatus.ready) return null;

        final ids =
            value.groups
                .map((group) => group.id)
                .where((id) => id.isNotEmpty)
                .toList()
              ..sort();

        return ids.join(',');
      }),
    );

    final groupsState = ref.read(homeGroupsProvider);

    if (groupsState.syncStatus != GroupSyncStatus.ready) {
      return {};
    }

    final groups = groupsState.groups;
    final sync = ref.watch(syncServiceProvider);

    final subscriptions = <StreamSubscription<DatedShiftsMap>>[];
    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final subscription = sync
          .watchCalendarSchedule(group.id)
          .listen(
            (schedule) {
              if (disposed) return;

              state = {...state, group.id: AsyncData(schedule)};
            },
            onError: (Object error, StackTrace stackTrace) {
              if (disposed) return;

              debugPrint(
                'Calendar schedule sync error for ${group.name}: $error',
              );

              state = {...state, group.id: AsyncError(error, stackTrace)};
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

    return {
      for (final group in groups)
        if (group.id.isNotEmpty) group.id: const AsyncLoading<DatedShiftsMap>(),
    };
  }

  DatedShiftsMap? scheduleFor(HomeGroup group) {
    return state[group.id]?.asData?.value;
  }

  Future<void> _changeDay(
    HomeGroup group,
    String day,
    void Function(List<CleaningShift>) change,
  ) async {
    if (group.id.isEmpty || ScheduleDates.fromKey(day) == null) {
      throw ArgumentError('Invalid group or date.');
    }

    final schedule = scheduleFor(group);

    if (schedule == null) {
      throw StateError('Calendar not loaded.');
    }

    final previous = List<CleaningShift>.from(
      schedule[day] ?? const <CleaningShift>[],
    );

    final updated = List<CleaningShift>.from(previous);

    change(updated);

    await ref
        .read(syncServiceProvider)
        .updateCalendarDay(group.id, day, updated, expectedShifts: previous);
  }

  void _checkIndex(List<CleaningShift> shifts, int index) {
    if (index < 0 || index >= shifts.length) {
      throw StateError('Shift no longer available.');
    }
  }

  Future<void> addShift(HomeGroup group, String day, CleaningShift shift) {
    return _changeDay(group, day, (shifts) {
      shifts.add(shift);
    });
  }

  Future<void> setShiftCompleted(
    HomeGroup group,
    String day,
    int shiftIndex,
    bool isCompleted,
  ) {
    return _changeDay(group, day, (shifts) {
      _checkIndex(shifts, shiftIndex);

      shifts[shiftIndex] = shifts[shiftIndex].copyWith(
        isCompleted: isCompleted,
      );
    });
  }

  Future<void> updateShift(
    HomeGroup group,
    String day,
    int shiftIndex,
    CleaningShift updatedShift,
  ) {
    return _changeDay(group, day, (shifts) {
      _checkIndex(shifts, shiftIndex);

      shifts[shiftIndex] = updatedShift;
    });
  }

  Future<void> deleteShift(HomeGroup group, String day, int shiftIndex) {
    return _changeDay(group, day, (shifts) {
      _checkIndex(shifts, shiftIndex);

      shifts.removeAt(shiftIndex);
    });
  }

Future<int> generateAndSaveShifts(
    HomeGroup group, {
    required List<String> dateKeys,
    required List<String> rooms,
    required List<GroupMember> members,
    required ShiftGenerationConfig config,
  }) async {
    if (group.id.isEmpty) {
      throw StateError('Invalid home group.');
    }

    final existing = scheduleFor(group);
    if (existing == null) {
      throw StateError('Calendar not loaded.');
    }

    final additions = ShiftGenerator.generateAdditions(
      dateKeys: dateKeys,
      rooms: rooms,
      members: members,
      existingSchedule: existing,
      config: config,
    );

    if (additions.isEmpty) return 0;

    return ref
        .read(syncServiceProvider)
        .applyGeneratedShifts(group.id, additions);
  }


}

final calendarScheduleProvider =
    NotifierProvider<CalendarScheduleNotifier, CalendarSchedulesState>(
      CalendarScheduleNotifier.new,
    );
