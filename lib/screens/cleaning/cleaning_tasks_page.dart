import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/adaptive_layout.dart';

import '../../providers.dart';
import 'add_room_page.dart';
import 'dialogs/create_custom_task_dialog.dart';
import 'dialogs/rename_room_dialog.dart';
import 'widgets/empty_cleaning_tasks_card.dart';
export 'add_room_page.dart';
part 'widgets/room_card.dart';

enum _RoomMenuAction { manageTasks, renameRoom, deleteRoom }

class CleaningTasksPage extends ConsumerStatefulWidget {
  final String? focusedRoom;

  const CleaningTasksPage({super.key, this.focusedRoom});

  @override
  ConsumerState<CleaningTasksPage> createState() => _CleaningTasksPageState();
}

class _CleaningTasksPageState extends ConsumerState<CleaningTasksPage> {
  bool _busy = false;

  bool _isActive(HomeGroup group) =>
      mounted &&
      ref.read(homeGroupsProvider).activeGroup?.id == group.id &&
      ref.read(homeGroupsProvider).syncStatus == GroupSyncStatus.ready;

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save(HomeGroup group, Future<void> Function() action) async {
    if (_busy || !_isActive(group)) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (_isActive(group)) {
        _message(
          error is StateError
              ? error.message.toString()
              : 'Unable to save. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importSuggestedTasks(HomeGroup group) async {
    await _save(group, () async {
      final count = await ref
          .read(cleaningTasksProvider.notifier)
          .importSuggestedTasks(group);
      if (!_isActive(group)) return;
      _message(
        count == 0
            ? 'Suggested tasks are already in this group.'
            : 'Added $count suggested tasks.',
      );
    });
  }

  Future<void> _createCustomTask(HomeGroup group, List<String> rooms) async {
    if (_busy || !_isActive(group)) return;
    final input = await showDialog<CustomCleaningTaskInput>(
      context: context,
      builder: (_) => CreateCustomTaskDialog(rooms: List.unmodifiable(rooms)),
    );
    if (!_isActive(group) || input == null) return;
    await _save(group, () async {
      final count = await ref
          .read(cleaningTasksProvider.notifier)
          .createCustomTask(
            group,
            roomName: input.roomName,
            taskName: input.taskName,
            createRoom: input.createRoom,
          );
      if (!_isActive(group)) return;
      _message(
        count == 0
            ? 'This task is already in the selected room.'
            : 'Task added.',
      );
    });
  }

  Future<void> addRoom(HomeGroup group) async {
    if (_busy || !_isActive(group)) return;
    final roomName = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (context) => const AddRoomPage()),
    );
    //if (!_isActive(group) || roomName == null || roomName.trim().isEmpty)
    //return;

    if (!_isActive(group) || roomName == null || roomName.trim().isEmpty) {
      return;
    }
    await _save(group, () async {
      final added = await ref
          .read(cleaningTasksProvider.notifier)
          .addRoom(group, roomName);
      if (!added) _message('This room already exists.');
    });
  }

  Future<void> addTask(
    HomeGroup group,
    String roomName,
    List<CleaningTask> expectedTasks,
  ) async {
    if (_busy || !_isActive(group)) return;
    String taskName = '';

    final newTask = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Add task to $roomName',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: TextField(
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Task name',
              hintText: 'e.g. Clean the fridge',
            ),
            onChanged: (value) {
              taskName = value;
            },
            onSubmitted: (value) {
              Navigator.pop(dialogContext, value.trim());
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, taskName.trim());
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (!_isActive(group) || newTask == null || newTask.isEmpty) return;
    await _save(
      group,
      () => ref
          .read(cleaningTasksProvider.notifier)
          .addTask(group, roomName, newTask, expectedTasks: expectedTasks),
    );
  }

  Future<void> _manageTasksModal(HomeGroup activeGroup, String roomName) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, _) {
            final group = sheetRef.watch(homeGroupsProvider);
            if (group.activeGroup?.id != activeGroup.id ||
                group.syncStatus != GroupSyncStatus.ready) {
              return const SafeArea(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('The active group changed. Close this panel.'),
                ),
              );
            }
            final roomData = sheetRef.watch(
              cleaningTasksForGroupProvider(activeGroup.id),
            );
            if (roomData.isLoading ||
                roomData.hasError ||
                roomData.asData == null) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: TextButton(
                    onPressed: () => sheetRef.invalidate(
                      cleaningTasksForGroupProvider(activeGroup.id),
                    ),
                    child: Text(
                      roomData.hasError
                          ? 'Could not load tasks. Retry'
                          : 'Loading tasks…',
                    ),
                  ),
                ),
              );
            }
            final tasks = roomData.asData!.value[roomName];
            if (tasks == null) {
              return const SafeArea(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('This room no longer exists.'),
                ),
              );
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Manage tasks - $roomName',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Edit or delete the tasks for this room.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (tasks.isEmpty)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No tasks in this room yet.',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: tasks.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: Theme.of(context).dividerColor,
                          ),
                          itemBuilder: (context, index) {
                            final task = tasks[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                task.name,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Rename task',
                                    icon: Icon(
                                      Icons.edit_outlined,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                    onPressed: () async {
                                      final newName = await showDialog<String>(
                                        context: context,
                                        builder: (_) => RenameRoomDialog(
                                          initialName: task.name,
                                          isTask: true,
                                        ),
                                      );

                                      if (!_isActive(activeGroup) ||
                                          newName == null ||
                                          newName.trim().isEmpty ||
                                          newName.trim() == task.name) {
                                        return;
                                      }
                                      await _save(activeGroup, () async {
                                        final renamed = await ref
                                            .read(
                                              cleaningTasksProvider.notifier,
                                            )
                                            .renameTask(
                                              activeGroup,
                                              roomName,
                                              index,
                                              task.name,
                                              newName,
                                              expectedTasks: tasks,
                                            );
                                        //if (!renamed)
                                        //_message('Could not rename task.');
                                        if (!renamed) {
                                          _message('Could not rename task.');
                                        }
                                      });
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete task',
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    ),
                                    onPressed: () async {
                                      await _save(
                                        activeGroup,
                                        () => ref
                                            .read(
                                              cleaningTasksProvider.notifier,
                                            )
                                            .deleteTask(
                                              activeGroup,
                                              roomName,
                                              index,
                                              expectedTasks: tasks,
                                            ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _renameRoomDialog(
    HomeGroup activeGroup,
    String currentRoomName,
    List<CleaningTask> expectedTasks,
  ) async {
    if (_busy || !_isActive(activeGroup)) return;
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return RenameRoomDialog(initialName: currentRoomName);
      },
    );

    /*if (!_isActive(activeGroup) ||
        newName == null ||
        newName.trim().isEmpty ||
        newName.trim() == currentRoomName)
      return;*/

    if (!_isActive(activeGroup) ||
        newName == null ||
        newName.trim().isEmpty ||
        newName.trim() == currentRoomName) {
      return;
    }
    await _save(activeGroup, () async {
      final renamed = await ref
          .read(cleaningTasksProvider.notifier)
          .renameRoom(
            activeGroup,
            currentRoomName,
            newName,
            expectedTasks: expectedTasks,
          );
      /*if (!renamed)
        _message('Could not rename room. Check the name and try again.');*/

      if (!renamed) {
        _message('Could not rename room. Check the name and try again.');
      }
    });
  }

  Future<void> _confirmDeleteRoom(
    HomeGroup activeGroup,
    String roomName,
    List<CleaningTask> expectedTasks,
  ) async {
    if (_busy || !_isActive(activeGroup)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Delete room',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: Text(
            'Remove "$roomName", its tasks and unfinished current and future shifts?',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (!_isActive(activeGroup) || confirmed != true) return;
    await _save(activeGroup, () async {
      final deleted = await ref
          .read(cleaningTasksProvider.notifier)
          .deleteRoom(activeGroup, roomName, expectedTasks: expectedTasks);
      if (!deleted) _message('Could not delete room. Please try again.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text('Tasks'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              color: Theme.of(context).cardColor,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cleaning_services_outlined,
                      size: 44,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No active home group',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Create or select a home group first to organize cleaning tasks by room.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final roomData = ref.watch(cleaningTasksForGroupProvider(activeGroup.id));
    if (roomData.isLoading || roomData.hasError || roomData.asData == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tasks')),
        body: Center(
          child: roomData.hasError
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Unable to load cleaning tasks.'),
                    TextButton(
                      onPressed: () => ref.invalidate(
                        cleaningTasksForGroupProvider(activeGroup.id),
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                )
              : const CircularProgressIndicator(),
        ),
      );
    }
    final rawRooms = roomData.asData!.value;
    final hasTasks = rawRooms.values.any((tasks) => tasks.isNotEmpty);

    const preferredOrder = ['Kitchen', 'Bathroom', 'Living Room'];
    final sortedKeys = rawRooms.keys.toList()
      ..sort((a, b) {
        final idxA = preferredOrder.indexOf(a);
        final idxB = preferredOrder.indexOf(b);
        if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
        if (idxA != -1) return -1;
        if (idxB != -1) return 1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });

    final focusedRoom = widget.focusedRoom;
    if (focusedRoom != null && sortedKeys.remove(focusedRoom)) {
      sortedKeys.insert(0, focusedRoom);
    }

    final tasksByRoom = <String, List<CleaningTask>>{
      for (final key in sortedKeys) key: rawRooms[key]!,
    };

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Tasks'),
        actions: [
          if (rawRooms.isEmpty)
            IconButton(
              tooltip: 'Add room',
              icon: const Icon(Icons.add),
              onPressed: _busy ? null : () => addRoom(activeGroup),
            ),
        ],
      ),
      body: AdaptiveCardList(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        rowGap: 14,
        header: [
          if (_busy) const LinearProgressIndicator(),
          if (!hasTasks) ...[
            EmptyCleaningTasksCard(
              onImport: _busy ? null : () => _importSuggestedTasks(activeGroup),
              onCreate: _busy
                  ? null
                  : () => _createCustomTask(activeGroup, sortedKeys),
            ),
            if (tasksByRoom.isNotEmpty) const SizedBox(height: 20),
          ],

          // Empty rooms are still manageable; only the empty group hides
          // the usual room-list header and duplicate Add Room button.
          if (tasksByRoom.isNotEmpty) ...[
            Text(
              'Tasks by room',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Manage the cleaning tasks for each room.',
              style: TextStyle(
                fontSize: 15,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _busy ? null : () => addRoom(activeGroup),
                icon: const Icon(Icons.add, size: 20),
                label: const Text(
                  'Add Room',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),

            const SizedBox(height: 18),
          ],
        ],
        cards: [
          for (final room in tasksByRoom.entries)
            _RoomCard(
              roomName: room.key,
              tasks: room.value,
              enabled: !_busy,
              onAddTask: () => addTask(activeGroup, room.key, room.value),
              onMenuSelected: (action) {
                switch (action) {
                  case _RoomMenuAction.manageTasks:
                    _manageTasksModal(activeGroup, room.key);
                  case _RoomMenuAction.renameRoom:
                    _renameRoomDialog(activeGroup, room.key, room.value);
                  case _RoomMenuAction.deleteRoom:
                    _confirmDeleteRoom(activeGroup, room.key, room.value);
                }
              },
            ),
        ],
      ),
    );
  }
}
