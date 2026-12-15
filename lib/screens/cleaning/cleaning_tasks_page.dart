

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_theme.dart';
import '../../providers.dart';

enum _RoomMenuAction {
  deleteTasks,
  renameRoom,
  deleteRoom,
}

class CleaningTasksPage extends ConsumerStatefulWidget {
  const CleaningTasksPage({super.key});

  @override
  ConsumerState<CleaningTasksPage> createState() =>
      _CleaningTasksPageState();
}

class _CleaningTasksPageState
    extends ConsumerState<CleaningTasksPage> {
  Future<void> addRoom() async {
    final roomName = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (context) => const AddRoomPage(),
      ),
    );

    if (!mounted || roomName == null || roomName.isEmpty) {
      return;
    }

    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    final added = await ref
        .read(cleaningTasksProvider.notifier)
        .addRoom(activeGroup, roomName);

    if (!mounted) return;

    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This room already exists.'),
        ),
      );
    }
  }

  Future<void> addTask(String roomName) async {
    String taskName = '';

    final newTask = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Add task to $roomName',
            style: const TextStyle(color: AppTheme.inkDark),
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
                backgroundColor: AppTheme.sageAccent,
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

    final activeGroup =
        ref.read(homeGroupsProvider).activeGroup;

    if (activeGroup == null) {
      return;
    }

    await ref.read(cleaningTasksProvider.notifier).addTask(
          activeGroup,
          roomName,
          newTask,
        );
  }

  Future<void> _manageTasksModal(
    HomeGroup activeGroup,
    String roomName,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.cardBg,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, _) {
            final latestGroup =
                sheetRef.watch(homeGroupsProvider).activeGroup ??
                    activeGroup;
            final roomsMap = sheetRef
                    .watch(cleaningTasksProvider)[latestGroup] ??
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
                      'Delete tasks — $roomName',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tap the trash icon to remove a task from this room.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (tasks.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No tasks in this room yet.',
                          style: TextStyle(color: AppTheme.inkMuted),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: tasks.length,
                          separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            color: AppTheme.cardBorder,
                          ),
                          itemBuilder: (context, index) {
                            final task = tasks[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                task.name,
                                style: TextStyle(
                                  color: task.isCompleted
                                      ? AppTheme.inkMuted
                                      : AppTheme.inkDark,
                                  decoration: task.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              trailing: IconButton(
                                tooltip: 'Delete task',
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                                onPressed: () {
                                  sheetRef
                                      .read(
                                        cleaningTasksProvider
                                            .notifier,
                                      )
                                      .deleteTask(
                                        latestGroup,
                                        roomName,
                                        index,
                                      );
                                },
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
        return _RenameRoomDialog(initialName: currentRoomName);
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
          content: Text('Could not rename room (name already exists).'),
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
          backgroundColor: AppTheme.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Delete room',
            style: TextStyle(color: AppTheme.inkDark),
          ),
          content: Text(
            'Remove "$roomName" and all its tasks?',
            style: const TextStyle(color: AppTheme.inkMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    await ref
        .read(cleaningTasksProvider.notifier)
        .deleteRoom(activeGroup, roomName);
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup =
        ref.watch(homeGroupsProvider).activeGroup;

    final cleaningTasks = ref.watch(cleaningTasksProvider);

    if (activeGroup == null) {
      return Scaffold(
        backgroundColor: AppTheme.creamBg,
        appBar: AppBar(
          backgroundColor: AppTheme.creamBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text(
            'Cleaning Tasks',
            style: TextStyle(
              color: AppTheme.inkDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              color: AppTheme.cardBg,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: AppTheme.cardBorder),
              ),
              child: const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cleaning_services_outlined,
                      size: 44,
                      color: AppTheme.sageAccent,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No active home group',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Create or select a home group first to organize cleaning tasks by room.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: AppTheme.inkMuted,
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

    final rawRooms =
        cleaningTasks[activeGroup] ?? initialCleaningTasks();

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

    final tasksByRoom = <String, List<CleaningTask>>{
      for (final key in sortedKeys) key: rawRooms[key]!,
    };

    return Scaffold(
      backgroundColor: AppTheme.creamBg,
      appBar: AppBar(
        backgroundColor: AppTheme.creamBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Cleaning Tasks',
          style: TextStyle(
            color: AppTheme.inkDark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          const Text(
            'Tasks by room',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Check off tasks when they are completed.',
            style: TextStyle(
              fontSize: 15,
              color: AppTheme.inkMuted,
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.sageAccent,
                foregroundColor: Colors.white,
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
              onToggleTask: (index, value) {
                ref
                    .read(cleaningTasksProvider.notifier)
                    .setTaskCompleted(
                      activeGroup,
                      room.key,
                      index,
                      value,
                    );
              },
              onAddTask: () => addTask(room.key),
              onMenuSelected: (action) {
                switch (action) {
                  case _RoomMenuAction.deleteTasks:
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

class _RoomCard extends StatelessWidget {
  final String roomName;
  final List<CleaningTask> tasks;
  final void Function(int index, bool value) onToggleTask;
  final VoidCallback onAddTask;
  final void Function(_RoomMenuAction action) onMenuSelected;

  const _RoomCard({
    required this.roomName,
    required this.tasks,
    required this.onToggleTask,
    required this.onAddTask,
    required this.onMenuSelected,
  });

  @override
  Widget build(BuildContext context) {
    final completedCount =
        tasks.where((task) => task.isCompleted).length;
    final allDone =
        tasks.isNotEmpty && completedCount == tasks.length;

    return Card(
      color: AppTheme.cardBg,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          roomName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.inkDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: allDone
                              ? const Color(0xFFDDF0E2)
                              : const Color(0xFFEDE8DF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          tasks.isEmpty
                              ? 'Empty'
                              : '$completedCount/${tasks.length}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: allDone
                                ? const Color(0xFF3E7A4D)
                                : AppTheme.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<_RoomMenuAction>(
                  icon: const Icon(
                    Icons.more_vert,
                    color: AppTheme.inkMuted,
                  ),
                  color: AppTheme.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppTheme.cardBorder),
                  ),
                  onSelected: onMenuSelected,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _RoomMenuAction.deleteTasks,
                      child: Row(
                        children: [
                          Icon(
                            Icons.playlist_remove_outlined,
                            size: 20,
                            color: AppTheme.inkDark,
                          ),
                          SizedBox(width: 10),
                          Text('Delete tasks'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _RoomMenuAction.renameRoom,
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 20,
                            color: AppTheme.inkDark,
                          ),
                          SizedBox(width: 10),
                          Text('Rename room'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _RoomMenuAction.deleteRoom,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: Colors.red,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete room',
                            style: TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: Text(
                'No tasks yet. Tap "Add Task" below to create one.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.inkMuted,
                ),
              ),
            )
          else
            for (int index = 0; index < tasks.length; index++)
              CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10),
                activeColor: AppTheme.sageAccent,
                checkboxShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                title: Text(
                  tasks[index].name,
                  strutStyle: const StrutStyle(
                    fontSize: 16,
                    height: 1.3,
                    forceStrutHeight: true,
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    color: tasks[index].isCompleted
                        ? AppTheme.inkMuted
                        : AppTheme.inkDark,
                    decoration: tasks[index].isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: AppTheme.inkMuted,
                  ),
                ),
                value: tasks[index].isCompleted,
                onChanged: (bool? value) {
                  onToggleTask(index, value ?? false);
                },
              ),

          const Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: AppTheme.cardBorder,
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.sageAccent,
              ),
              onPressed: onAddTask,
              icon: const Icon(Icons.add, size: 19),
              label: const Text(
                'Add Task',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RenameRoomDialog extends StatefulWidget {
  final String initialName;

  const _RenameRoomDialog({required this.initialName});

  @override
  State<_RenameRoomDialog> createState() => _RenameRoomDialogState();
}

class _RenameRoomDialogState extends State<_RenameRoomDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: const Text(
        'Rename room',
        style: TextStyle(color: AppTheme.inkDark),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'New room name',
        ),
        onSubmitted: (value) {
          Navigator.pop(context, value.trim());
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.sageAccent,
          ),
          onPressed: () =>
              Navigator.pop(context, _controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class AddRoomPage extends StatefulWidget {
  const AddRoomPage({super.key});

  @override
  State<AddRoomPage> createState() => _AddRoomPageState();
}

class _AddRoomPageState extends State<AddRoomPage> {
  final TextEditingController _roomController =
      TextEditingController();

  void _saveRoom() {
    final roomName = _roomController.text.trim();

    if (roomName.isEmpty) {
      return;
    }

    Navigator.of(context).pop(roomName);
  }

  @override
  void dispose() {
    _roomController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.creamBg,
      appBar: AppBar(
        backgroundColor: AppTheme.creamBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Add Room',
          style: TextStyle(
            color: AppTheme.inkDark,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Card(
          color: AppTheme.cardBg,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppTheme.cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Enter the name of the new room.',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.inkDark,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _roomController,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Room name',
                    hintText: 'e.g. Bedroom',
                    filled: true,
                    fillColor: AppTheme.creamBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: AppTheme.cardBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: AppTheme.cardBorder),
                    ),
                  ),
                  onSubmitted: (_) {
                    _saveRoom();
                  },
                ),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.sageAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _saveRoom,
                  child: const Text(
                    'Save Room',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}




