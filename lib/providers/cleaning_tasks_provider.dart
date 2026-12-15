import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/group_data.dart';
import '../models/home_group.dart';
import '../models/cleaning_task.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';

// CLEANING TASKS NOTIFIER (sincronizzato per tutti i gruppi dell'utente)
class CleaningTasksNotifier extends Notifier<GroupTasksMap> {
  bool _roomsEqual(RoomTasksMap a, RoomTasksMap b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final otherTasks = b[entry.key];
      if (otherTasks == null || otherTasks.length != entry.value.length) {
        return false;
      }
      for (int i = 0; i < entry.value.length; i++) {
        if (entry.value[i].name != otherTasks[i].name ||
            entry.value[i].isCompleted != otherTasks[i].isCompleted) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  GroupTasksMap build() {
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

    final subscriptions = <StreamSubscription<RoomTasksMap>>[];
    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final sub = sync.watchCleaningTasks(group.id).listen(
        (rooms) {
          if (disposed) return;

          final currentRooms = state[group];
          if (currentRooms != null && _roomsEqual(currentRooms, rooms)) {
            return;
          }

          state = {
            ...state,
            group: rooms,
          };
        },
        onError: (Object error, StackTrace stackTrace) {
          if (disposed) return;
          debugPrint('Cleaning tasks sync error: $error');
        },
      );

      subscriptions.add(sub);
    }

    ref.onDispose(() {
      disposed = true;
      for (final sub in subscriptions) {
        unawaited(sub.cancel());
      }
    });

    return {};
  }

  RoomTasksMap roomsFor(HomeGroup group) {
    for (final entry in state.entries) {
      if (entry.key.id == group.id) {
        return entry.value;
      }
    }
    return {};
  }

  Future<bool> addRoom(HomeGroup group, String roomName) async {
    final name = roomName.trim();
    if (name.isEmpty || group.id.isEmpty) return false;

    final rooms = roomsFor(group);
    final alreadyExists = rooms.keys.any(
      (room) => room.toLowerCase() == name.toLowerCase(),
    );
    if (alreadyExists) return false;

    final updated = {
      ...rooms,
      name: <CleaningTask>[],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
    return true;
  }

  Future<void> addTask(
    HomeGroup group,
    String roomName,
    String taskName,
  ) async {
    final name = taskName.trim();
    if (name.isEmpty || group.id.isEmpty) return;

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];
    if (tasks == null) return;

    final updated = {
      ...rooms,
      roomName: [
        ...tasks,
        CleaningTask(name: name),
      ],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }

  Future<void> setTaskCompleted(
    HomeGroup group,
    String roomName,
    int taskIndex,
    bool isCompleted,
  ) async {
    if (group.id.isEmpty) return;

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];
    if (tasks == null || taskIndex < 0 || taskIndex >= tasks.length) {
      return;
    }

    final updatedTasks = List<CleaningTask>.from(tasks);
    updatedTasks[taskIndex] = tasks[taskIndex].copyWith(
      isCompleted: isCompleted,
    );

    final updated = {
      ...rooms,
      roomName: updatedTasks,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }

  Future<void> deleteTask(
    HomeGroup group,
    String roomName,
    int taskIndex,
  ) async {
    if (group.id.isEmpty) return;

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];
    if (tasks == null || taskIndex < 0 || taskIndex >= tasks.length) {
      return;
    }

    final updatedTasks = List<CleaningTask>.from(tasks)
      ..removeAt(taskIndex);

    final updated = {
      ...rooms,
      roomName: updatedTasks,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }

  Future<bool> renameRoom(
    HomeGroup group,
    String oldRoomName,
    String newRoomName,
  ) async {
    final trimmed = newRoomName.trim();
    if (trimmed.isEmpty || group.id.isEmpty) return false;
    if (trimmed == oldRoomName) return true;

    final rooms = roomsFor(group);
    if (!rooms.containsKey(oldRoomName)) return false;

    final alreadyExists = rooms.keys.any(
      (room) =>
          room != oldRoomName &&
          room.toLowerCase() == trimmed.toLowerCase(),
    );
    if (alreadyExists) return false;

    final updated = <String, List<CleaningTask>>{
      for (final entry in rooms.entries)
        if (entry.key == oldRoomName)
          trimmed: entry.value
        else
          entry.key: entry.value,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
    return true;
  }

  Future<void> deleteRoom(
    HomeGroup group,
    String roomName,
  ) async {
    if (group.id.isEmpty) return;

    final rooms = roomsFor(group);
    if (!rooms.containsKey(roomName)) return;

    final updated = <String, List<CleaningTask>>{
      for (final entry in rooms.entries)
        if (entry.key != roomName) entry.key: entry.value,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }
}

final cleaningTasksProvider =
    NotifierProvider<CleaningTasksNotifier, GroupTasksMap>(
  CleaningTasksNotifier.new,
);
