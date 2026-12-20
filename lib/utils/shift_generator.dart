


import '../models/cleaning_shift.dart';
import '../models/group_member.dart';

enum ShiftGenerationScope {
  currentWeek,
  remainingMonth,
}

class ShiftGenerationConfig {
  final ShiftGenerationScope scope;
  final int shiftsPerDay;
  final bool skipDaysWithShifts;
  final Map<String, Set<String>> absencesByDate;

  const ShiftGenerationConfig({
    this.scope = ShiftGenerationScope.currentWeek,
    this.shiftsPerDay = 1,
    this.skipDaysWithShifts = true,
    this.absencesByDate = const {},
  });
}

class ShiftGenerator {
  ShiftGenerator._();

  static List<GroupMember> realRoommates(Iterable<GroupMember> members) {
    final seenUids = <String>{};
    final result = <GroupMember>[];

    for (final member in members) {
      final uid = member.uid.trim();
      if (uid.isEmpty || uid.startsWith('legacy_')) continue;
      if (seenUids.add(uid)) {
        result.add(member);
      }
    }

    result.sort(
      (a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
    );
    return result;
  }

  static Map<String, List<CleaningShift>> generateAdditions({
    required List<String> dateKeys,
    required List<String> rooms,
    required List<GroupMember> members,
    required Map<String, List<CleaningShift>> existingSchedule,
    required ShiftGenerationConfig config,
  }) {
    final cleanRooms = <String>[];
    final seenRooms = <String>{};
    for (final room in rooms) {
      final trimmed = room.trim();
      if (trimmed.isEmpty) continue;
      if (seenRooms.add(trimmed.toLowerCase())) {
        cleanRooms.add(trimmed);
      }
    }

    final roommates = realRoommates(members);
    final shiftsPerDay = config.shiftsPerDay.clamp(1, 5);

    if (dateKeys.isEmpty || cleanRooms.isEmpty || roommates.isEmpty) {
      return const {};
    }

    final sortedKeys = List<String>.from(dateKeys)..sort();

    final loadByUid = <String, int>{
      for (final member in roommates) member.uid: 0,
    };

    for (final key in sortedKeys) {
      for (final shift in existingSchedule[key] ?? const <CleaningShift>[]) {
        if (loadByUid.containsKey(shift.assignedToUid)) {
          loadByUid[shift.assignedToUid] = loadByUid[shift.assignedToUid]! + 1;
        }
      }
    }

    var roomCursor = 0;
    final additions = <String, List<CleaningShift>>{};

    for (final key in sortedKeys) {
      final currentShifts = existingSchedule[key] ?? const <CleaningShift>[];

      if (config.skipDaysWithShifts && currentShifts.isNotEmpty) {
        continue;
      }

      final absentUids = config.absencesByDate[key] ?? const <String>{};
      final availableToday = roommates
          .where((m) => !absentUids.contains(m.uid))
          .toList();

      if (availableToday.isEmpty) continue;

      final usedRoomsToday = <String>{
        for (final shift in currentShifts) shift.room.trim().toLowerCase(),
      };

      final dayAdditions = <CleaningShift>[];

      for (var i = 0; i < shiftsPerDay; i++) {
        final orderedMembers = List<GroupMember>.from(availableToday)
          ..sort((a, b) {
            final loadCmp = (loadByUid[a.uid] ?? 0).compareTo(
              loadByUid[b.uid] ?? 0,
            );
            if (loadCmp != 0) return loadCmp;
            return a.displayName.toLowerCase().compareTo(
              b.displayName.toLowerCase(),
            );
          });

        final assignee = orderedMembers.first;

        String? chosenRoom;
        for (var offset = 0; offset < cleanRooms.length; offset++) {
          final candidate =
              cleanRooms[(roomCursor + offset) % cleanRooms.length];
          final candidateKey = candidate.toLowerCase();
          if (!usedRoomsToday.contains(candidateKey)) {
            chosenRoom = candidate;
            usedRoomsToday.add(candidateKey);
            roomCursor = (roomCursor + offset + 1) % cleanRooms.length;
            break;
          }
        }

        if (chosenRoom == null) break;

        dayAdditions.add(
          CleaningShift(
            room: chosenRoom,
            assignedTo: assignee.displayName,
            assignedToUid: assignee.uid,
            isCompleted: false,
          ),
        );

        loadByUid[assignee.uid] = (loadByUid[assignee.uid] ?? 0) + 1;
      }

      if (dayAdditions.isNotEmpty) {
        additions[key] = dayAdditions;
      }
    }

    return additions;
  }
}