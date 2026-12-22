import 'package:flutter/material.dart';

import '../../../utils/schedule_dates.dart';
import '../../../utils/shift_generator.dart';

class GenerateShiftsDialog extends StatefulWidget {
  final ShiftGenerationScope initialScope;
  final DateTime selectedDate;
  final int roommateCount;
  final List<String> rooms;

  const GenerateShiftsDialog({
    super.key,
    required this.initialScope,
    required this.selectedDate,
    required this.roommateCount,
    required this.rooms,
  });

  @override
  State<GenerateShiftsDialog> createState() => _GenerateShiftsDialogState();
}

class _GenerateShiftsDialogState extends State<GenerateShiftsDialog> {
  late ShiftGenerationScope _scope;
  bool _avoidItalianHolidays = false;
  late final Map<String, int> _weekly;
  late final Map<String, int> _monthly;

  Map<String, int> get _frequencies =>
      _scope == ShiftGenerationScope.week ? _weekly : _monthly;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
    _weekly = {for (final room in widget.rooms) room: 1};
    _monthly = {for (final room in widget.rooms) room: 1};
  }

  @override
  Widget build(BuildContext context) {
    final days = ShiftGenerator.periodDays(widget.selectedDate, _scope);
    final maxFrequency = days.length;
    final period = _scope == ShiftGenerationScope.week
        ? '${ScheduleDates.key(days.first)} – ${ScheduleDates.key(days.last)}'
        : ScheduleDates.monthLabel(widget.selectedDate);
    final isPast = days.last.isBefore(ScheduleDates.dateOnly(DateTime.now()));

    return AlertDialog(
      backgroundColor: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Auto-generate shifts'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Assign shifts fairly across ${widget.roommateCount} roommates.',
            ),
            const SizedBox(height: 16),
            SegmentedButton<ShiftGenerationScope>(
              segments: const [
                ButtonSegment(
                  value: ShiftGenerationScope.week,
                  label: Text('Week'),
                ),
                ButtonSegment(
                  value: ShiftGenerationScope.month,
                  label: Text('Month'),
                ),
              ],
              selected: {_scope},
              onSelectionChanged: (selection) {
                setState(() => _scope = selection.first);
              },
            ),
            const SizedBox(height: 8),
            Text(period),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Avoid Italian public holidays'),
              subtitle: const Text(
                'Only new shifts; existing shifts keep their dates.',
              ),
              value: _avoidItalianHolidays,
              onChanged: (value) => setState(() {
                _avoidItalianHolidays = value ?? false;
              }),
            ),
            const SizedBox(height: 16),
            Text(
              _scope == ShiftGenerationScope.week
                  ? 'Cleanings per room this week'
                  : 'Cleanings per room this month',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            for (final room in widget.rooms)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text(room)),
                    DropdownButton<int>(
                      value: _frequencies[room],
                      items: [
                        for (var n = 0; n <= maxFrequency; n++)
                          DropdownMenuItem(value: n, child: Text('$n')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _frequencies[room] = value);
                        }
                      },
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Text(
              isPast
                  ? 'Choose the current or a future period to generate shifts.'
                  : 'Existing shifts count towards the target. Missing shifts '
                        'are added from today onwards, respecting absences and '
                        'rotating rooms using cleaning history. Set 0 to skip a room.',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: isPast || !_frequencies.values.any((n) => n > 0)
              ? null
              : () => Navigator.of(context).pop(
                  ShiftGenerationConfig(
                    scope: _scope,
                    avoidItalianHolidays: _avoidItalianHolidays,
                    repetitionsByRoom: Map.of(_frequencies),
                  ),
                ),
          child: const Text('Generate'),
        ),
      ],
    );
  }
}
