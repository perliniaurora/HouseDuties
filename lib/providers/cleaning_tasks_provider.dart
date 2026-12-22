import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cleaning_task.dart';
import '../models/group_data.dart';
import '../models/home_group.dart';
import '../models/home_groups_state.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';

final cleaningTasksForGroupProvider = StreamProvider.autoDispose
    .family<RoomTasksMap, String>((ref, groupId) {
      final ready = ref.watch(
        homeGroupsProvider.select(
          (state) =>
              state.syncStatus == GroupSyncStatus.ready &&
              state.groups.any((group) => group.id == groupId),
        ),
      );
      if (!ready || groupId.isEmpty) return const Stream<RoomTasksMap>.empty();
      return ref.watch(syncServiceProvider).watchCleaningTasks(groupId);
    });

// Schedule still consumes the original group-to-room map. Its values are
// derived from exactly the same group streams used by Cleaning Tasks.
class CleaningTasksNotifier extends Notifier<GroupTasksMap> {
  @override
  GroupTasksMap build() {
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
    final result = <HomeGroup, RoomTasksMap>{};
    for (final group in ref.read(homeGroupsProvider).groups) {
      if (group.id.isEmpty) continue;
      final data = ref.watch(cleaningTasksForGroupProvider(group.id));
      if (!data.isLoading && !data.hasError && data.asData != null) {
        result[group] = data.asData!.value;
      }
    }
    return result;
  }

  RoomTasksMap roomsFor(HomeGroup group) => state[group] ?? {};

  List<CleaningTask> _loadedRoom(HomeGroup group, String room) {
    final tasks = state[group]?[room];
    if (tasks == null) throw StateError('Room tasks are not ready.');
    return tasks;
  }

  Future<int> importSuggestedTasks(HomeGroup group) =>
      ref.read(syncServiceProvider).importSuggestedCleaningTasks(group.id);

  Future<int> createCustomTask(
    HomeGroup group, {
    required String roomName,
    required String taskName,
    required bool createRoom,
  }) => ref
      .read(syncServiceProvider)
      .createCustomCleaningTask(
        group.id,
        roomName: roomName,
        taskName: taskName,
        createRoom: createRoom,
      );

  Future<bool> addRoom(HomeGroup group, String roomName) async {
    return ref.read(syncServiceProvider).createCleaningRoom(group.id, roomName);
  }

  Future<void> addTask(
    HomeGroup group,
    String roomName,
    String taskName, {
    List<CleaningTask>? expectedTasks,
  }) async {
    final name = taskName.trim();
    if (name.isEmpty) return;
    final expected = expectedTasks ?? _loadedRoom(group, roomName);
    await ref
        .read(syncServiceProvider)
        .updateCleaningRoomTasks(
          group.id,
          roomName,
          expected: expected,
          proposed: [
            ...expected,
            CleaningTask(name: name),
          ],
          append: true,
        );
  }

  Future<void> setTaskCompleted(
    HomeGroup group,
    String roomName,
    int taskIndex,
    bool isCompleted, {
    List<CleaningTask>? expectedTasks,
  }) async {
    final expected = expectedTasks ?? _loadedRoom(group, roomName);
    _checkIndex(expected, taskIndex);
    final proposed = [...expected];
    proposed[taskIndex] = proposed[taskIndex].copyWith(
      isCompleted: isCompleted,
    );
    await ref
        .read(syncServiceProvider)
        .updateCleaningRoomTasks(
          group.id,
          roomName,
          expected: expected,
          proposed: proposed,
        );
  }

  void _checkIndex(List<CleaningTask> tasks, int index) {
    if (index < 0 || index >= tasks.length) {
      throw StateError('Task no longer available.');
    }
  }

  Future<bool> renameTask(
    HomeGroup group,
    String roomName,
    int taskIndex,
    String oldName,
    String newName, {
    List<CleaningTask>? expectedTasks,
  }) async {
    final name = newName.trim();
    if (name.isEmpty) return false;
    final expected = expectedTasks ?? _loadedRoom(group, roomName);
    _checkIndex(expected, taskIndex);
    if (expected[taskIndex].name != oldName) {
      throw StateError('Task changed. Please try again.');
    }
    final proposed = [...expected];
    proposed[taskIndex] = proposed[taskIndex].copyWith(name: name);
    await ref
        .read(syncServiceProvider)
        .updateCleaningRoomTasks(
          group.id,
          roomName,
          expected: expected,
          proposed: proposed,
        );
    return true;
  }

  Future<void> deleteTask(
    HomeGroup group,
    String roomName,
    int taskIndex, {
    List<CleaningTask>? expectedTasks,
  }) async {
    final expected = expectedTasks ?? _loadedRoom(group, roomName);
    _checkIndex(expected, taskIndex);
    final proposed = [...expected]..removeAt(taskIndex);
    await ref
        .read(syncServiceProvider)
        .updateCleaningRoomTasks(
          group.id,
          roomName,
          expected: expected,
          proposed: proposed,
        );
  }

  Future<bool> renameRoom(
    HomeGroup group,
    String oldRoomName,
    String newRoomName, {
    List<CleaningTask>? expectedTasks,
  }) async {
    return ref
        .read(syncServiceProvider)
        .updateRoomAndShifts(
          group.id,
          oldRoomName,
          newRoomName: newRoomName,
          expectedTasks: expectedTasks ?? _loadedRoom(group, oldRoomName),
        );
  }

  Future<bool> deleteRoom(
    HomeGroup group,
    String roomName, {
    List<CleaningTask>? expectedTasks,
  }) async {
    return ref
        .read(syncServiceProvider)
        .updateRoomAndShifts(
          group.id,
          roomName,
          expectedTasks: expectedTasks ?? _loadedRoom(group, roomName),
        );
  }
}

final cleaningTasksProvider =
    NotifierProvider<CleaningTasksNotifier, GroupTasksMap>(
      CleaningTasksNotifier.new,
    );
