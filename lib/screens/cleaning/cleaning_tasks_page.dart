import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart';
import 'dialogs/rename_room_dialog.dart';
import 'add_room_page.dart';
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
  Future<void> addRoom() async {
    final roomName = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (context) => const AddRoomPage()),
    );

    if (!mounted || roomName == null || roomName.isEmpty) {
      return;
    }

    final activeGroup = ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    final added = await ref
        .read(cleaningTasksProvider.notifier)
        .addRoom(activeGroup, roomName);

    if (!mounted) return;

    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This room already exists.')),
      );
    }
  }

  Future<void> addTask(String roomName) async {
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

    if (!mounted || newTask == null || newTask.isEmpty) {
      return;
    }

    final activeGroup = ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    await ref
        .read(cleaningTasksProvider.notifier)
        .addTask(activeGroup, roomName, newTask);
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
            final latestGroup =
                sheetRef.watch(homeGroupsProvider).activeGroup ?? activeGroup;
            final roomsMap =
                sheetRef.watch(cleaningTasksProvider)[latestGroup] ??
                initialCleaningTasks();
            final tasks = roomsMap[roomName] ?? const <CleaningTask>[];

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

                                      if (!mounted ||
                                          newName == null ||
                                          newName.trim().isEmpty ||
                                          newName.trim() == task.name) {
                                        return;
                                      }

                                      final renamed = await ref
                                          .read(cleaningTasksProvider.notifier)
                                          .renameTask(
                                            latestGroup,
                                            roomName,
                                            index,
                                            task.name,
                                            newName,
                                          );

                                      if (!mounted) return;

                                      if (!renamed) {
                                        ScaffoldMessenger.of(this.context)
                                            .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Could not rename task.',
                                                ),
                                              ),
                                            );
                                      }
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
                                    onPressed: () {
                                      sheetRef
                                          .read(cleaningTasksProvider.notifier)
                                          .deleteTask(
                                            latestGroup,
                                            roomName,
                                            index,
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
  ) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return RenameRoomDialog(initialName: currentRoomName);
      },
    );

    if (!mounted ||
        newName == null ||
        newName.isEmpty ||
        newName == currentRoomName) {
      return;
    }

    final renamed = await ref
        .read(cleaningTasksProvider.notifier)
        .renameRoom(activeGroup, currentRoomName, newName);

    if (!mounted) return;

    if (!renamed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not rename room. Check the name and your connection.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteRoom(
    HomeGroup activeGroup,
    String roomName,
  ) async {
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
            'Remove "$roomName", all its tasks and its scheduled cleaning shifts?',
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

    if (!mounted || confirmed != true) return;

    final deleted = await ref
        .read(cleaningTasksProvider.notifier)
        .deleteRoom(activeGroup, roomName);

    if (!mounted) return;

    if (!deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete room. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;

    final cleaningTasks = ref.watch(cleaningTasksProvider);

    if (activeGroup == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            'Cleaning Tasks',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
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

    final rawRooms = cleaningTasks[activeGroup] ?? initialCleaningTasks();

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
        title: Text(
          'Cleaning Tasks',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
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
              onPressed: addRoom,
              icon: const Icon(Icons.add, size: 20),
              label: const Text(
                'Add Room',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),

          const SizedBox(height: 18),

          for (final room in tasksByRoom.entries) ...[
            _RoomCard(
              roomName: room.key,
              tasks: room.value,
              onAddTask: () => addTask(room.key),
              onMenuSelected: (action) {
                switch (action) {
                  case _RoomMenuAction.manageTasks:
                    _manageTasksModal(activeGroup, room.key);
                  case _RoomMenuAction.renameRoom:
                    _renameRoomDialog(activeGroup, room.key);
                  case _RoomMenuAction.deleteRoom:
                    _confirmDeleteRoom(activeGroup, room.key);
                }
              },
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}
