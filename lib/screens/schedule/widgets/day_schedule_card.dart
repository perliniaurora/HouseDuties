part of '../schedule_page.dart';

class _DayScheduleCard extends StatelessWidget {
  final String dayName;
  final bool isToday;
  final List<CleaningShift> shifts;
  final List<CalendarDayMarker> assignmentMarkers;
  final Future<void> Function(int index, bool value) onToggleShift;
  final VoidCallback onAddShift;
  final void Function(String room)? onOpenRoom;
  final void Function(_DayMenuAction action) onMenuSelected;
  final bool Function(int index) canRequestExchange;
  final void Function(int index, _OwnShiftAction action) onOwnShiftAction;

  const _DayScheduleCard({
    required this.dayName,
    required this.isToday,
    required this.shifts,
    required this.assignmentMarkers,
    required this.onToggleShift,
    required this.onAddShift,
    required this.onOpenRoom,
    required this.onMenuSelected,
    required this.canRequestExchange,
    required this.onOwnShiftAction,
  });

  @override
  Widget build(BuildContext context) {
    final successColor = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSuccess
        : AppColors.success;
    final completedCount = shifts.where((shift) => shift.isCompleted).length;
    final allDone = shifts.isNotEmpty && completedCount == shifts.length;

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
                          dayName,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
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
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Today',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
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
                              ? successColor.withValues(alpha: 0.14)
                              : Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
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
                PopupMenuButton<_DayMenuAction>(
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
                      value: _DayMenuAction.editShifts,
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 20,
                            color: Theme.of(context).colorScheme.onSurface,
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
                            color: Theme.of(context).colorScheme.error,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete shifts',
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

          if (shifts.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: Text(
                'No shifts scheduled for this day.',
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (int index = 0; index < shifts.length; index++)
              Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                      ),
                      activeColor: Theme.of(context).colorScheme.primary,
                      checkboxShape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      title: Text(
                        shifts[index].room,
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
                              ? Theme.of(context).colorScheme.onSurfaceVariant
                              : Theme.of(context).colorScheme.onSurface,
                          decoration: shifts[index].isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          decorationColor: Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant,
                        ),
                      ),
                      subtitle: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 4, right: 6),
                            child: CalendarColorDot(
                              color: assignmentMarkers[index].color,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              shifts[index].scheduleSubtitle,
                              style: TextStyle(
                                fontSize: 13,
                                color:
                                    shifts[index].isUnassigned &&
                                        !shifts[index].isCompleted
                                    ? Theme.of(context)
                                          .colorScheme
                                          .onSecondaryContainer
                                    : Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      value: shifts[index].isCompleted,
                      onChanged:
                          shifts[index].isUnassigned &&
                              !shifts[index].isCompleted
                          ? null
                          : (bool? value) {
                              onToggleShift(index, value ?? false);
                            },
                    ),
                  ),
                  if (canRequestExchange(index))
                    PopupMenuButton<_OwnShiftAction>(
                      tooltip: 'Shift actions',
                      onSelected: (action) => onOwnShiftAction(index, action),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: _OwnShiftAction.edit,
                          child: Text('Edit shift'),
                        ),
                        PopupMenuItem(
                          value: _OwnShiftAction.exchange,
                          child: Text('Request exchange'),
                        ),
                        PopupMenuItem(
                          value: _OwnShiftAction.delete,
                          child: Text('Delete shift'),
                        ),
                      ],
                    ),
                  if (onOpenRoom != null)
                    IconButton(
                      tooltip: 'View room tasks',
                      icon: Icon(
                        Icons.info_outline,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      onPressed: () {
                        onOpenRoom?.call(shifts[index].room);
                      },
                    ),
                ],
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
