import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/calendar_schedule.dart';
import '../models/calendar_group_data.dart';
import '../models/cleaning_shift.dart';
import '../models/home_group.dart';
import '../models/home_groups_state.dart';
import '../utils/schedule_dates.dart';
import 'holidays_provider.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';

import '../utils/shift_generator.dart';

typedef CalendarSchedulesState = Map<String, AsyncValue<DatedShiftsMap>>;

/// Single stream for Schedule: all three inputs come from the same
/// Firestore document. The original notifier is derived from this stream.
final calendarGroupDataForGroupProvider = StreamProvider.autoDispose
    .family<CalendarGroupData, String>((ref, groupId) {
      final ready = ref.watch(
        homeGroupsProvider.select(
          (state) =>
              state.syncStatus == GroupSyncStatus.ready &&
              state.groups.any((group) => group.id == groupId),
        ),
      );
      if (!ready || groupId.isEmpty) {
        return const Stream<CalendarGroupData>.empty();
      }
      return ref.watch(syncServiceProvider).watchCalendarGroup(groupId);
    });

class CalendarScheduleNotifier extends Notifier<CalendarSchedulesState> {
  @override
  CalendarSchedulesState build() {
    final ids = ref.watch(
      homeGroupsProvider.select((state) {
        if (state.syncStatus != GroupSyncStatus.ready) return '';
        final ids =
            state.groups
                .map((group) => group.id)
                .where((id) => id.isNotEmpty)
                .toList()
              ..sort();
        return ids.join(',');
      }),
    );
    if (ids.isEmpty) return {};
    return {
      for (final id in ids.split(','))
        id: ref
            .watch(calendarGroupDataForGroupProvider(id))
            .whenData((snapshot) => snapshot.shifts),
    };
  }

  DatedShiftsMap? scheduleFor(HomeGroup group) {
    return state[group.id]?.asData?.value;
  }

  Future<void> _changeDay(
    HomeGroup group,
    String day,
    void Function(List<CleaningShift>) change, {
    int? completedShiftIndex,
  }) async {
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
        .updateCalendarDay(
          group.id,
          day,
          updated,
          expectedShifts: previous,
          completedShiftIndex: completedShiftIndex,
        );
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
    }, completedShiftIndex: isCompleted ? shiftIndex : null);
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

  Future<ShiftGenerationResult> generateAndSaveShifts(
    HomeGroup group, {
    required DateTime selectedDate,
    required ShiftGenerationConfig config,
  }) async {
    if (group.id.isEmpty) {
      throw StateError('Invalid home group.');
    }

    if (scheduleFor(group) == null) {
      throw StateError('Calendar not loaded.');
    }

    final sync = ref.read(syncServiceProvider);
    final excludedDates = config.avoidItalianHolidays
        ? (await ref
                  .read(holidayServiceProvider)
                  .forDates(
                    ShiftGenerator.periodDays(selectedDate, config.scope),
                  ))
              .keys
              .toSet()
        : <String>{};

    if (!ref.mounted ||
        ref.read(homeGroupsProvider).activeGroup?.id != group.id) {
      throw StateError('Active group changed. Reopen auto-generate.');
    }

    return sync.applyGeneratedShifts(
      group.id,
      selectedDate: selectedDate,
      config: config,
      excludedDates: excludedDates,
    );
  }
}

final calendarScheduleProvider =
    NotifierProvider<CalendarScheduleNotifier, CalendarSchedulesState>(
      CalendarScheduleNotifier.new,
    );
