import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../utils/schedule_dates.dart';

class AbsencesDialog extends StatefulWidget {
  const AbsencesDialog({
    super.key,
    required this.currentUid,
    required this.absencesByDate,
    required this.onAddRange,
    required this.onRemoveOwnDate,
    this.onSaveChanges,
    this.initialDate,
  });

  final String currentUid;
  final Map<String, Set<String>> absencesByDate;
  final Future<void> Function(DateTime start, DateTime end) onAddRange;
  final Future<void> Function(String dateKey) onRemoveOwnDate;

  /// Opzionale: se passato, esegue rimozioni ed eventuale aggiunta quando
  /// l'utente preme "Save period". Se `start` e `end` sono null, significa che
  /// l'utente ha solo rimosso delle date senza selezionare un nuovo periodo.
  final Future<void> Function(
    DateTime? start,
    DateTime? end,
    List<String> removedDateKeys,
  )?
  onSaveChanges;

  final DateTime? initialDate;

  @override
  State<AbsencesDialog> createState() => _AbsencesDialogState();
}

class _AbsencesDialogState extends State<AbsencesDialog> {
  late DateTime _startDate;
  late DateTime _endDate;
  late List<String> _upcomingDateKeys;
  final Set<String> _pendingDeleteKeys = <String>{};

  bool _hasPickedRange = false;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final today = ScheduleDates.dateOnly(DateTime.now());
    final last = ScheduleDates.addDays(today, 365);
    final selected = ScheduleDates.dateOnly(widget.initialDate ?? today);
    final base = selected.isBefore(today)
        ? today
        : selected.isAfter(last)
        ? last
        : selected;
    _startDate = base;
    _endDate = base;

    final todayKey = ScheduleDates.key(ScheduleDates.dateOnly(DateTime.now()));
    final keys = <String>[];
    for (final entry in widget.absencesByDate.entries) {
      final dateKey = entry.key;
      if (dateKey.compareTo(todayKey) < 0) continue;
      if (entry.value.contains(widget.currentUid)) {
        keys.add(dateKey);
      }
    }
    keys.sort();
    _upcomingDateKeys = keys;
  }

  Future<void> _pickRange() async {
    final today = ScheduleDates.dateOnly(DateTime.now());
    final last = ScheduleDates.addDays(today, 365);
    DateTime clamp(DateTime date) => date.isBefore(today)
        ? today
        : date.isAfter(last)
        ? last
        : date;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: last,
      initialDateRange: DateTimeRange(
        start: clamp(_startDate),
        end: clamp(_endDate),
      ),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _startDate = ScheduleDates.dateOnly(picked.start);
      _endDate = ScheduleDates.dateOnly(picked.end);
      _hasPickedRange = true;
      _error = null;
    });
  }

  Future<void> _confirmDeleteRow(String dateKey) async {
    final parsed = ScheduleDates.fromKey(dateKey);
    final label = parsed != null
        ? DateFormat('EEEE, d MMMM', 'en_US').format(parsed)
        : dateKey;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove absence?'),
        content: Text('Remove your absence on $label?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _upcomingDateKeys.remove(dateKey);
      _pendingDeleteKeys.add(dateKey);
      _error = null;
    });
  }

  Future<void> _savePeriod() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final removedKeys = _pendingDeleteKeys.toList()..sort();
    final shouldAddRange = _hasPickedRange || removedKeys.isEmpty;

    try {
      if (widget.onSaveChanges != null) {
        await widget.onSaveChanges!(
          shouldAddRange ? _startDate : null,
          shouldAddRange ? _endDate : null,
          removedKeys,
        );
      } else {
        for (final key in removedKeys) {
          await widget.onRemoveOwnDate(key);
        }
        if (shouldAddRange) {
          await widget.onAddRange(_startDate, _endDate);
        }
      }

      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = 'Could not save changes. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rangeText =
        '${ScheduleDates.key(_startDate)} -> ${ScheduleDates.key(_endDate)}';

    return AlertDialog(
      title: const Text('Absences & vacations'),
      scrollable: true,
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: _isSaving ? null : _pickRange,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(rangeText),
            ),
            const SizedBox(height: 8),
            Text(
              'Unfinished shifts during your absence will be reassigned to '
              'available roommates or left unassigned.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Your upcoming absences',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (_upcomingDateKeys.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No upcoming absences.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              ..._upcomingDateKeys.map((dateKey) {
                final parsed = ScheduleDates.fromKey(dateKey);
                final label = parsed != null
                    ? DateFormat('EEEE, d MMMM', 'en_US').format(parsed)
                    : dateKey;

                return ListTile(
                  key: ValueKey(dateKey),
                  contentPadding: EdgeInsets.zero,
                  title: Text(label),
                  trailing: IconButton(
                    tooltip: 'Delete absence',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _isSaving
                        ? null
                        : () => _confirmDeleteRow(dateKey),
                  ),
                );
              }),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _savePeriod,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
