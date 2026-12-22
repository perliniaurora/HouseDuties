import '../models/calendar_schedule.dart';
import '../models/cleaning_shift.dart';
import '../models/group_member.dart';
import 'schedule_dates.dart';

class AbsentShiftAssignmentException implements Exception {
  const AbsentShiftAssignmentException();

  @override
  String toString() => 'This roommate is absent on the selected date.';
}

class InvalidShiftAssignmentException implements Exception {
  final String message;
  const InvalidShiftAssignmentException(this.message);

  @override
  String toString() => message;
}

class AbsenceShiftAdjustment {
  AbsenceShiftAdjustment._();

  /// Resolve older name-only assignments only if the name is unambiguous.
  static String? ownerOf(CleaningShift shift, List<GroupMember> members) {
    final uid = shift.assignedToUid.trim();
    if (uid.isNotEmpty) return uid;

    final name = shift.assignedTo.trim().toLowerCase();
    if (name.isEmpty) return null;
    final matches = members
        .where((member) => member.displayName.toLowerCase() == name)
        .toList();
    return matches.length == 1 ? matches.single.uid : null;
  }

  /// Detect only new or changed incompatible shifts. Existing stale shifts
  /// must not prevent a user from deleting or completing an unrelated shift.
  static void validateDayChange({
    required List<CleaningShift> previous,
    required List<CleaningShift> next,
    required Set<String> absent,
    required List<GroupMember> members,
    Set<String>? registeredUids,
  }) {
    final unmatched = [...previous];
    for (final shift in next) {
      final owner = ownerOf(shift, members);
      final index = unmatched.indexWhere((old) {
        final a = old.toJson();
        final b = shift.toJson();
        return a.length == b.length &&
            a.entries.every((entry) => b[entry.key] == entry.value);
      });
      if (index >= 0) {
        unmatched.removeAt(index);
        continue;
      }
      if (shift.isCompleted) continue;
      if (registeredUids != null) {
        if (shift.isUnassigned) {
          if (registeredUids.any((uid) => !absent.contains(uid))) {
            throw InvalidShiftAssignmentException(
              'Select an available roommate.',
            );
          }
          continue;
        }
        if (!registeredUids.contains(shift.assignedToUid)) {
          throw InvalidShiftAssignmentException(
            'Select a registered group member.',
          );
        }
      }
      if (owner != null && absent.contains(owner)) {
        throw const AbsentShiftAssignmentException();
      }
    }
  }

  /// Return changed days only; never move dates, remove visits or change
  /// completed shifts. Use authenticated group members as replacement owners.
  static DatedShiftsMap adjust({
    required DatedShiftsMap schedule,
    required Iterable<String> affectedDates,
    required DateTime today,
    required List<GroupMember> members,
    required Set<String> registeredUids,
    required Map<String, Set<String>> absences,
    bool fillUnassigned = false,
    bool repairInvalidOwners = false,
  }) {
    final todayKey = ScheduleDates.key(today);
    final dates =
        affectedDates
            .where(
              (date) =>
                  ScheduleDates.fromKey(date) != null &&
                  date.compareTo(todayKey) >= 0,
            )
            .toSet()
            .toList()
          ..sort();
    final working = {
      for (final entry in schedule.entries) entry.key: [...entry.value],
    };
    final changed = <String, List<CleaningShift>>{};
    final registered = <String, GroupMember>{
      for (final member in members)
        if (registeredUids.contains(member.uid)) member.uid: member,
    };

    for (final date in dates) {
      final shifts = working[date];
      if (shifts == null || shifts.isEmpty) continue;
      final absent = absences[date] ?? const <String>{};
      final available = registered.values
          .where((member) => !absent.contains(member.uid))
          .toList();
      final week = ScheduleDates.weekDays(ScheduleDates.fromKey(date)!);
      final start = ScheduleDates.key(week.first);
      final end = ScheduleDates.key(week.last);
      final historyStart = ScheduleDates.key(
        ScheduleDates.addDays(week.first, -28),
      );

      for (var index = 0; index < shifts.length; index++) {
        final shift = shifts[index];
        if (shift.isCompleted) continue;
        final uid = ownerOf(shift, members);
        final invalid =
            repairInvalidOwners &&
            !shift.isUnassigned &&
            !registered.containsKey(uid);
        final mustMove = invalid || (uid != null && absent.contains(uid));
        if (!mustMove && !(fillUnassigned && shift.isUnassigned)) {
          // Link an unambiguous old name-only assignment to its actual UID.
          if (repairInvalidOwners &&
              uid != null &&
              shift.assignedToUid.isEmpty &&
              registered.containsKey(uid)) {
            shifts[index] = shift.copyWith(assignedToUid: uid);
            changed[date] = shifts;
          }
          continue;
        }

        if (available.isEmpty) {
          if (!shift.isUnassigned) {
            shifts[index] = shift.copyWith(assignedTo: '', assignedToUid: '');
            changed[date] = shifts;
          }
          continue;
        }

        // Recompute after each replacement so several absences on one day
        // cannot repeatedly assign every shift to the same roommate.
        final weekLoad = <String, int>{};
        final dayLoad = <String, int>{};
        final recentRoomLoad = <String, int>{};
        final recentLoad = <String, int>{};
        final room = shift.room.trim().toLowerCase();
        for (final entry in working.entries) {
          final key = entry.key;
          if (key.compareTo(historyStart) < 0 || key.compareTo(end) > 0) {
            continue;
          }
          for (final other in entry.value) {
            final owner = ownerOf(other, members);
            if (owner == null || !registered.containsKey(owner)) continue;
            // Do not count invalid future assignments or unfinished past work.
            if (!other.isCompleted &&
                (key.compareTo(todayKey) < 0 ||
                    (absences[key] ?? const <String>{}).contains(owner))) {
              continue;
            }
            if (key.compareTo(start) >= 0) {
              weekLoad[owner] = (weekLoad[owner] ?? 0) + 1;
              if (key == date) {
                dayLoad[owner] = (dayLoad[owner] ?? 0) + 1;
              }
            }
            recentLoad[owner] = (recentLoad[owner] ?? 0) + 1;
            if (other.room.trim().toLowerCase() == room) {
              recentRoomLoad[owner] = (recentRoomLoad[owner] ?? 0) + 1;
            }
          }
        }

        int compareLoad(
          Map<String, int> counts,
          GroupMember a,
          GroupMember b,
        ) => (counts[a.uid] ?? 0).compareTo(counts[b.uid] ?? 0);

        available.sort((a, b) {
          final weekly = compareLoad(weekLoad, a, b);
          if (weekly != 0) return weekly;
          final daily = compareLoad(dayLoad, a, b);
          if (daily != 0) return daily;
          final rotation = compareLoad(recentRoomLoad, a, b);
          if (rotation != 0) return rotation;
          final recent = compareLoad(recentLoad, a, b);
          return recent != 0 ? recent : a.uid.compareTo(b.uid);
        });

        final replacement = available.first;
        shifts[index] = shift.copyWith(
          assignedTo: replacement.displayName,
          assignedToUid: replacement.uid,
        );
        changed[date] = shifts;
      }
    }
    return changed;
  }
}
