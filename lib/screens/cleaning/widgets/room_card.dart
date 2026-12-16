part of '../cleaning_tasks_page.dart';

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
    final successColor = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSuccess
        : const Color(0xFF047857);
    final completedCount = tasks.where((task) => task.isCompleted).length;
    final allDone = tasks.isNotEmpty && completedCount == tasks.length;

    return Card(
      color: Theme.of(context).cardColor,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Theme.of(context).dividerColor),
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
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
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
                              ? successColor.withValues(alpha: 0.14)
                              : Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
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
                                ? successColor
                                : Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<_RoomMenuAction>(
                  icon: Icon(
                    Icons.more_vert,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  color: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                  onSelected: onMenuSelected,
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: _RoomMenuAction.deleteTasks,
                      child: Row(
                        children: [
                          Icon(
                            Icons.playlist_remove_outlined,
                            size: 20,
                            color: Theme.of(context).colorScheme.onSurface,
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
                            color: Theme.of(context).colorScheme.onSurface,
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
                            color: Theme.of(context).colorScheme.error,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete room',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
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
            Padding(
              padding: EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: Text(
                'No tasks yet. Tap "Add Task" below to create one.',
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (int index = 0; index < tasks.length; index++)
              CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                activeColor: Theme.of(context).colorScheme.primary,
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
                        ? Theme.of(context).colorScheme.onSurfaceVariant
                        : Theme.of(context).colorScheme.onSurface,
                    decoration: tasks[index].isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant,
                  ),
                ),
                value: tasks[index].isCompleted,
                onChanged: (bool? value) {
                  onToggleTask(index, value ?? false);
                },
              ),

          Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: Theme.of(context).dividerColor,
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.primary,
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
