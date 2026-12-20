import 'package:flutter/material.dart';

import '../../../utils/shift_generator.dart';

class GenerateShiftsDialog extends StatefulWidget {
  final ShiftGenerationScope initialScope;
  final int roommateCount;
  final int roomCount;

  const GenerateShiftsDialog({
    super.key,
    required this.initialScope,
    required this.roommateCount,
    required this.roomCount,
  });

  @override
  State<GenerateShiftsDialog> createState() => _GenerateShiftsDialogState();
}

class _GenerateShiftsDialogState extends State<GenerateShiftsDialog> {
  late ShiftGenerationScope _scope;
  int _shiftsPerDay = 1;
  bool _skipDaysWithShifts = true;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
    if (widget.roomCount > 0) {
      _shiftsPerDay = 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxPerDay = widget.roomCount.clamp(1, 3);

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
              'Balanced across ${widget.roommateCount} real roommates '
              'and ${widget.roomCount} rooms.',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Period',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            SegmentedButton<ShiftGenerationScope>(
              segments: const [
                ButtonSegment(
                  value: ShiftGenerationScope.currentWeek,
                  label: Text('This week'),
                ),
                ButtonSegment(
                  value: ShiftGenerationScope.remainingMonth,
                  label: Text('Rest of month'),
                ),
              ],
              selected: {_scope},
              onSelectionChanged: (selection) {
                setState(() => _scope = selection.first);
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Shifts per day',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: [
                for (var n = 1; n <= maxPerDay; n++)
                  ButtonSegment(value: n, label: Text('$n')),
              ],
              selected: {_shiftsPerDay.clamp(1, maxPerDay)},
              onSelectionChanged: (selection) {
                setState(() => _shiftsPerDay = selection.first);
              },
            ),
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Skip days that already have shifts'),
              subtitle: const Text(
                'Keeps existing and completed shifts untouched.',
              ),
              value: _skipDaysWithShifts,
              onChanged: (value) {
                setState(() => _skipDaysWithShifts = value);
              },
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
          onPressed: () {
            Navigator.of(context).pop(
              ShiftGenerationConfig(
                scope: _scope,
                shiftsPerDay: _shiftsPerDay.clamp(1, maxPerDay),
                skipDaysWithShifts: _skipDaysWithShifts,
              ),
            );
          },
          child: const Text('Generate'),
        ),
      ],
    );
  }
}