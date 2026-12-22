import '../models/cleaning_task.dart';
import '../models/cleaning_shift.dart';
import '../models/group_data.dart';

/// Tasks are stored as ordered lists, without stable IDs. A destructive edit
/// must therefore match the room snapshot from which the user chose the row.
class CleaningTaskChanges {
  CleaningTaskChanges._();

  static List<CleaningTask> decodeList(Object? raw) {
    if (raw is! List) throw StateError('Invalid cleaning tasks.');
    return [for (final item in raw) _decodeTask(item)];
  }

  static CleaningTask _decodeTask(Object? raw) {
    if (raw is! Map ||
        raw['name'] is! String ||
        (raw['isCompleted'] != null && raw['isCompleted'] is! bool)) {
      throw StateError('Invalid cleaning task.');
    }
    return CleaningTask.fromJson(Map<String, dynamic>.from(raw));
  }

  static RoomTasksMap decodeRooms(Object? raw) {
    if (raw is! Map) throw StateError('Cleaning tasks unavailable.');
    final rooms = <String, List<CleaningTask>>{};
    for (final entry in raw.entries) {
      final name = entry.key;
      if (name is! String || name.trim().isEmpty) {
        throw StateError('Invalid room.');
      }
      rooms[name] = decodeList(entry.value);
    }
    return rooms;
  }

  static bool equal(List<CleaningTask> a, List<CleaningTask> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].name != b[i].name || a[i].isCompleted != b[i].isCompleted) {
        return false;
      }
    }
    return true;
  }

  // Historical shifts can reference a removed room. Permit them to remain
  // unchanged, but never create or modify a shift using a missing room.
  static void validateShiftRooms({
    required Set<String> rooms,
    required List<CleaningShift> previous,
    required List<CleaningShift> next,
  }) {
    final remaining = [...previous];
    for (final shift in next) {
      if (rooms.contains(shift.room)) continue;
      final fields = shift.toJson();
      final index = remaining.indexWhere((candidate) {
        final other = candidate.toJson();
        return other.length == fields.length &&
            fields.entries.every((entry) => other[entry.key] == entry.value);
      });
      if (index < 0) {
        throw StateError('The room no longer exists. Choose another room.');
      }
      remaining.removeAt(index);
    }
  }

  /// Concurrent additions are safe only if the originally displayed rows
  /// are still an unchanged prefix. Never recreate a missing room.
  static List<CleaningTask> apply({
    required List<CleaningTask>? current,
    required List<CleaningTask> expected,
    required List<CleaningTask> proposed,
    bool append = false,
  }) {
    if (current == null) throw StateError('This room no longer exists.');
    if (append) {
      if (proposed.length != expected.length + 1 ||
          !equal(expected, proposed.take(expected.length).toList()) ||
          current.length < expected.length ||
          !equal(expected, current.take(expected.length).toList())) {
        throw StateError('Room tasks changed. Please try again.');
      }
      return [...current, proposed.last];
    }
    if (!equal(current, expected)) {
      throw StateError('Room tasks changed. Please try again.');
    }
    return proposed;
  }
}
