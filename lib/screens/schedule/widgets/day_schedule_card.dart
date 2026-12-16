part of '../weekly_schedule_page.dart';

class _DayScheduleCard extends StatelessWidget {
  final String dayName;
  final bool isToday;
  final List<CleaningShift> shifts;
  final Future<void> Function(int index, bool value) onToggleShift;
  final VoidCallback onAddShift;
  final void Function(_DayMenuAction action) onMenuSelected;

  const _DayScheduleCard({
    required this.dayName,
    required this.isToday,
    required this.shifts,
    required this.onToggleShift,
    required this.onAddShift,
    required this.onMenuSelected,
  });

  @override
  Widget build(BuildContext context) {
    final completedCount =
        shifts.where((shift) => shift.isCompleted).length;
    final allDone =
        shifts.isNotEmpty && completedCount == shifts.length;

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
                          dayName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.inkDark,
                          ),
                        ),
                      ),
                      if (isToday) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDDE8FA),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Today',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF355C8C),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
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
                          shifts.isEmpty
                              ? 'Empty'
                              : '$completedCount/${shifts.length}',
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
                PopupMenuButton<_DayMenuAction>(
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
                      value: _DayMenuAction.editShifts,
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 20,
                            color: AppTheme.inkDark,
                          ),
                          SizedBox(width: 10),
                          Text('Edit shifts'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _DayMenuAction.deleteShifts,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: Colors.red,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete shifts',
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

          if (shifts.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: Text(
                'No shifts scheduled for this day.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.inkMuted,
                ),
              ),
            )
          else
            for (int index = 0; index < shifts.length; index++)
              CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10),
                activeColor: AppTheme.sageAccent,
                checkboxShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                title: Text(
                  shifts[index].task,
                  strutStyle: const StrutStyle(
                    fontSize: 16,
                    height: 1.3,
                    forceStrutHeight: true,
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                    color: shifts[index].isCompleted
                        ? AppTheme.inkMuted
                        : AppTheme.inkDark,
                    decoration: shifts[index].isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: AppTheme.inkMuted,
                  ),
                ),
                subtitle: Text(
                  '${shifts[index].room} • Assigned to: ${shifts[index].assignedTo}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.inkMuted,
                  ),
                ),
                value: shifts[index].isCompleted,
                onChanged: (bool? value) {
                  onToggleShift(index, value ?? false);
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
              onPressed: onAddShift,
              icon: const Icon(Icons.add, size: 19),
              label: const Text(
                'Add Shift',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
