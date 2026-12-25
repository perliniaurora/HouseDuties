import '../models/cleaning_shift.dart';
import '../models/group_member.dart';
import 'schedule_dates.dart';

enum ShiftGenerationScope { week, month }

class ShiftGenerationConfig {
  final ShiftGenerationScope scope;
  final Map<String, int> repetitionsByRoom;
  final bool avoidItalianHolidays;

  const ShiftGenerationConfig({
    required this.scope,
    required this.repetitionsByRoom,
    this.avoidItalianHolidays = false,
  });
}

class ShiftGenerationResult {
  final Map<String, List<CleaningShift>> additions;
  final Map<String, int> missingByRoom;

  const ShiftGenerationResult({
    required this.additions,
    required this.missingByRoom,
  });

  int get addedCount =>
      additions.values.fold(0, (total, shifts) => total + shifts.length);
}

class ShiftGenerator {
  ShiftGenerator._();

  static List<GroupMember> realRoommates(Iterable<GroupMember> members) {
    final byUid = <String, GroupMember>{};
    for (final member in members) {
      final uid = member.uid.trim();

      if (!member.isRegistered ||
          uid.isEmpty ||
          uid.startsWith('legacy_') ||
          uid.startsWith('local_')) {
        continue;
      }
      byUid.putIfAbsent(uid, () => GroupMember(uid: uid, name: member.name));
    }

    return byUid.values.toList()..sort((a, b) => a.uid.compareTo(b.uid));
  }

  static List<DateTime> periodDays(
    DateTime selectedDate,
    ShiftGenerationScope scope,
  ) {
    if (scope == ShiftGenerationScope.week) {
      return ScheduleDates.weekDays(selectedDate);
    }
    final days = DateTime(selectedDate.year, selectedDate.month + 1, 0).day;
    return [
      for (var day = 1; day <= days; day++)
        DateTime(selectedDate.year, selectedDate.month, day),
    ];
  }

  static int _distance(String a, String b) {
    // UTC calendar dates avoid daylight-saving changes in day distances.
    final first = DateTime.parse('${a}T00:00:00Z');
    final second = DateTime.parse('${b}T00:00:00Z');
    return first.difference(second).inDays.abs();
  }

  static String _roomKey(String name) => name.trim().toLowerCase();

  static ShiftGenerationResult generateAdditions({
    required DateTime selectedDate,
    required DateTime today,
    required List<GroupMember> members,
    required Map<String, List<CleaningShift>> existingSchedule,
    required Map<String, Set<String>> absencesByDate,
    required ShiftGenerationConfig config,
    Set<String>? excludedDates,
  }) {
    if (config.avoidItalianHolidays && excludedDates == null) {
      throw StateError('Holiday dates must be loaded before generation.');
    }
    final blockedDates = config.avoidItalianHolidays
        ? excludedDates!
        : const <String>{};
    final roommates = realRoommates(members);
    final period = periodDays(selectedDate, config.scope);
    final periodKeys = period.map(ScheduleDates.key).toList();
    final periodStart = periodKeys.first;
    final periodEnd = periodKeys.last;
    final todayKey = ScheduleDates.key(today);
    final historyStart = ScheduleDates.key(
      ScheduleDates.addDays(period.first, -28),
    );
    final candidates = periodKeys.where((key) {
      return key.compareTo(todayKey) >= 0 &&
          !blockedDates.contains(key) &&
          roommates.any(
            (member) =>
                !(absencesByDate[key] ?? const <String>{}).contains(member.uid),
          );
    }).toList();

    final roomDates = <String, Set<String>>{};
    final load = <String, int>{for (final member in roommates) member.uid: 0};
    final roomLoad = <String, Map<String, int>>{};
    final assignments = <String, Map<String, Set<String>>>{};
    final dayLoad = <String, Map<String, int>>{};

    String? ownerOf(CleaningShift shift) {
      if (shift.assignedToUid.trim().isNotEmpty) {
        final uid = shift.assignedToUid.trim();
        return load.containsKey(uid) ? uid : null;
      }

      // Old shifts without a UID can only be matched by an unambiguous name.
      final name = shift.assignedTo.trim().toLowerCase();
      final matches = roommates.where(
        (member) => member.displayName.toLowerCase() == name,
      );
      return name.isNotEmpty && matches.length == 1 ? matches.single.uid : null;
    }

    void record(String key, CleaningShift shift, {required bool countLoad}) {
      final uid = ownerOf(shift);
      if (uid == null) return;
      final room = _roomKey(shift.room);
      final owners = assignments
          .putIfAbsent(room, () => {})
          .putIfAbsent(key, () => <String>{});
      // Multiple legacy tasks in the same room/day count as one room visit
      // for this roommate.
      if (!owners.add(uid)) return;
      if (!countLoad) return;
      load[uid] = load[uid]! + 1;
      final byUid = roomLoad.putIfAbsent(room, () => {});
      byUid[uid] = (byUid[uid] ?? 0) + 1;
      final byDay = dayLoad.putIfAbsent(key, () => {});
      byDay[uid] = (byDay[uid] ?? 0) + 1;
    }

    for (final entry in existingSchedule.entries) {
      final key = entry.key;
      if (ScheduleDates.fromKey(key) == null) continue;
      final inPeriod =
          key.compareTo(periodStart) >= 0 && key.compareTo(periodEnd) <= 0;
      final beforePeriod = key.compareTo(periodStart) < 0;
      for (final shift in entry.value) {
        if (inPeriod) {
          roomDates.putIfAbsent(_roomKey(shift.room), () => {}).add(key);
          record(key, shift, countLoad: true);
        } else if (beforePeriod &&
            (shift.isCompleted || key.compareTo(todayKey) >= 0)) {
          record(key, shift, countLoad: key.compareTo(historyStart) >= 0);
        }
      }
    }

    final additions = <String, List<CleaningShift>>{};
    final missing = <String, int>{};
    final slots = <String, List<String>>{};
    final requestedRooms = config.repetitionsByRoom.entries.toList()
      ..sort((a, b) {
        final frequency = b.value.compareTo(a.value);
        return frequency != 0 ? frequency : a.key.compareTo(b.key);
      });

    // First distribute room visits over available dates; do not modify any
    // existing shift, and never schedule a room twice on the same day.
    final dayCounts = {
      for (final key in periodKeys) key: existingSchedule[key]?.length ?? 0,
    };
    final seen = <String>{};
    for (final entry in requestedRooms) {
      final room = entry.key.trim();
      final roomKey = _roomKey(room);
      if (room.isEmpty || !seen.add(roomKey)) continue;
      final target = entry.value;
      if (target < 0 || target > period.length) {
        throw ArgumentError('Invalid room frequency.');
      }
      final dates = roomDates.putIfAbsent(roomKey, () => {});
      while (dates.length < target) {
        final available = candidates
            .where((key) => !dates.contains(key))
            .toList();
        if (available.isEmpty) break;
        int spacing(String key) {
          if (dates.isEmpty) return 0;
          return dates
              .map((other) => _distance(key, other))
              .reduce((a, b) => a < b ? a : b);
        }

        available.sort((a, b) {
          final distance = spacing(b).compareTo(spacing(a));
          if (distance != 0) return distance;
          final busy = dayCounts[a]!.compareTo(dayCounts[b]!);
          if (busy != 0) return busy;
          // Place first visits near the middle of evenly spaced intervals.
          final ideal = (dates.length + 0.5) * periodKeys.length / target;
          final offsetA = (periodKeys.indexOf(a) + 0.5 - ideal).abs();
          final offsetB = (periodKeys.indexOf(b) + 0.5 - ideal).abs();
          final position = offsetA.compareTo(offsetB);
          return position != 0 ? position : a.compareTo(b);
        });
        final key = available.first;
        dates.add(key);
        dayCounts[key] = dayCounts[key]! + 1;
        slots.putIfAbsent(key, () => []).add(room);
      }
      if (dates.length < target) missing[room] = target - dates.length;
    }

    // Assign chronologically, using completed history and all existing
    // assignments in the selected period, then update the load after each
    // new assignment.
    final slotKeys = slots.keys.toList()..sort();
    for (final key in slotKeys) {
      final absent = absencesByDate[key] ?? const <String>{};
      for (final room in slots[key]!) {
        final roomKey = _roomKey(room);
        final allowed = roommates
            .where((m) => !absent.contains(m.uid))
            .toList();
        final minLoad = allowed
            .map((m) => load[m.uid]!)
            .reduce((a, b) => a < b ? a : b);
        // Keep workloads close while allowing a one-shift difference to
        // rotate rooms instead of always selecting the same person.
        final eligible = allowed
            .where((m) => load[m.uid]! <= minLoad + 1)
            .toList();
        final byDate = assignments[roomKey] ?? const <String, Set<String>>{};
        final earlier =
            byDate.keys.where((date) => date.compareTo(key) < 0).toList()
              ..sort();
        final previousOwners = earlier.isEmpty
            ? const <String>{}
            : byDate[earlier.last]!;
        eligible.sort((a, b) {
          final repeat = (previousOwners.contains(a.uid) ? 1 : 0).compareTo(
            previousOwners.contains(b.uid) ? 1 : 0,
          );
          if (repeat != 0) return repeat;
          final roomCount = (roomLoad[roomKey]?[a.uid] ?? 0).compareTo(
            roomLoad[roomKey]?[b.uid] ?? 0,
          );
          if (roomCount != 0) return roomCount;
          final total = load[a.uid]!.compareTo(load[b.uid]!);
          if (total != 0) return total;
          final daily = (dayLoad[key]?[a.uid] ?? 0).compareTo(
            dayLoad[key]?[b.uid] ?? 0,
          );
          return daily != 0 ? daily : a.uid.compareTo(b.uid);
        });
        final assignee = eligible.first;
        final shift = CleaningShift(
          room: room,
          assignedTo: assignee.displayName,
          assignedToUid: assignee.uid,
        );
        additions.putIfAbsent(key, () => []).add(shift);
        record(key, shift, countLoad: true);
      }
    }

    return ShiftGenerationResult(additions: additions, missingByRoom: missing);
  }
}
