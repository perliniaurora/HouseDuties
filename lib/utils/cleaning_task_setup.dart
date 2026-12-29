import '../models/cleaning_task.dart';
import '../models/group_data.dart';
import 'cleaning_task_changes.dart';


class CleaningTaskSetupResult {
  final Map<String, dynamic> rooms;
  final int addedCount;

  const CleaningTaskSetupResult({
    required this.rooms,
    required this.addedCount,
  });
}

class CleaningTaskSetup {
  CleaningTaskSetup._();

  static String normalized(String name) =>
      name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  static String? _matchingRoom(Iterable<String> rooms, String name) {
    final key = normalized(name);
    final matches = rooms.where((room) => normalized(room) == key).toList();
    if (matches.length > 1) {
      throw StateError('Several rooms have the same name. Rename them first.');
    }
    return matches.isEmpty ? null : matches.single;
  }


  static CleaningTaskSetupResult importSuggested(Object? raw) {

    CleaningTaskChanges.decodeRooms(raw);
    final rooms = Map<String, dynamic>.from(raw as Map);
    var added = 0;

    for (final entry in initialCleaningTasks().entries) {
      final room = _matchingRoom(rooms.keys, entry.key) ?? entry.key;
      final rows = List<dynamic>.from(rooms[room] as List? ?? const []);
      final existingNames = CleaningTaskChanges.decodeList(rows)
          .map((task) => normalized(task.name))
          .toSet();

      for (final task in entry.value) {
        if (existingNames.add(normalized(task.name))) {
          rows.add(task.toJson());
          added++;
        }
      }
      rooms[room] = rows;
    }
    return CleaningTaskSetupResult(rooms: rooms, addedCount: added);
  }


  static CleaningTaskSetupResult createCustom(
    Object? raw, {
    required String roomName,
    required String taskName,
    required bool createRoom,
  }) {
    final decoded = CleaningTaskChanges.decodeRooms(raw);
    final rooms = Map<String, dynamic>.from(raw as Map);
    final room = createRoom ? roomName.trim() : roomName;
    final task = taskName.trim();

    if (room.trim().isEmpty || task.isEmpty) {
      throw StateError('Enter a room name and a task name.');
    }

    if (createRoom) {
      if (_matchingRoom(rooms.keys, room) != null) {
        throw StateError('This room already exists. Select it instead.');
      }
      rooms[room] = [CleaningTask(name: task).toJson()];
    } else {
      final current = decoded[room];
      if (current == null) {
        throw StateError('This room no longer exists. Choose another room.');
      }
      if (current.any((item) => normalized(item.name) == normalized(task))) {
        return CleaningTaskSetupResult(rooms: rooms, addedCount: 0);
      }
      rooms[room] = [
        ...(rooms[room] as List),
        CleaningTask(name: task).toJson(),
      ];
    }

    return CleaningTaskSetupResult(rooms: rooms, addedCount: 1);
  }
}
