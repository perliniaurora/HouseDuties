part of '../cleaning_tasks_page.dart';

class _RoomCard extends StatelessWidget {
  final String roomName;
  final List<CleaningTask> tasks;
  final bool enabled;
  final VoidCallback onAddTask;
  final void Function(_RoomMenuAction action) onMenuSelected;

  const _RoomCard({
    required this.roomName,
    required this.tasks,
    this.enabled = true,
    required this.onAddTask,
    required this.onMenuSelected,
  });

  @override
  Widget build(BuildContext context) {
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
                  child: Text(
                    roomName,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                PopupMenuButton<_RoomMenuAction>(
                  enabled: enabled,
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
                      value: _RoomMenuAction.manageTasks,
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_note,
                            size: 20,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          SizedBox(width: 10),
                          Text('Manage tasks'),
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
            for (final task in tasks)
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                leading: Icon(
                  Icons.circle,
                  size: 8,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  task.name,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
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
              onPressed: enabled ? onAddTask : null,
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
