import 'package:flutter/material.dart';

import '../../../models/shift_exchange.dart';
import '../../../models/group_member.dart';
import '../../../utils/group_profile_data.dart';
import '../../../utils/schedule_dates.dart';

class RequestExchangeDialog extends StatefulWidget {
  final ExchangeSlot offered;
  final List<ExchangeSlot> candidates;
  final List<GroupMember> members;

  const RequestExchangeDialog({
    super.key,
    required this.offered,
    required this.candidates,
    this.members = const [],
  });

  @override
  State<RequestExchangeDialog> createState() => _RequestExchangeDialogState();
}

class _RequestExchangeDialogState extends State<RequestExchangeDialog> {
  String? _memberUid;
  ExchangeSlot? _selected;

  @override
  Widget build(BuildContext context) {
    final members = {
      for (final slot in widget.candidates)
        slot.shift.assignedToUid: GroupProfileData.displayName(
          slot.shift.assignedToUid,
          slot.shift.assignedTo,
          widget.members,
        ),
    };
    final options = widget.candidates
        .where((slot) => slot.shift.assignedToUid == _memberUid)
        .toList();
    String dayLabel(ExchangeSlot slot) =>
        ScheduleDates.dayLabel(ScheduleDates.fromKey(slot.day)!);

    return AlertDialog(
      scrollable: true,
      title: const Text('Request exchange'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Your shift',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          Text(widget.offered.label),
          Text(dayLabel(widget.offered)),
          const SizedBox(height: 18),
          DropdownButton<String>(
            isExpanded: true,
            value: _memberUid,
            hint: const Text('Select a roommate'),
            items: [
              for (final entry in members.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (uid) => setState(() {
              _memberUid = uid;
              _selected = null;
            }),
          ),
          if (_memberUid != null) ...[
            const SizedBox(height: 12),
            const Text('Choose their shift'),
            for (final slot in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(slot.label),
                subtitle: Text(dayLabel(slot)),
                selected: identical(_selected, slot),
                trailing: Icon(
                  identical(_selected, slot)
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                onTap: () => setState(() => _selected = slot),
              ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _selected == null
              ? null
              : () => Navigator.of(context).pop(_selected),
          child: const Text('Send request'),
        ),
      ],
    );
  }
}
