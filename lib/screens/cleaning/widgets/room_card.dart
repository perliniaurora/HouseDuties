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
