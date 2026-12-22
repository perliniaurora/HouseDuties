import 'package:flutter/material.dart';

import '../../../models/home_group.dart';

/// Select an existing group; the caller applies the confirmed selection.
class GroupSwitchDialog extends StatelessWidget {
  final List<HomeGroup> groups;
  final String? activeGroupId;

  const GroupSwitchDialog({
    super.key,
    required this.groups,
    required this.activeGroupId,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return AlertDialog(
      scrollable: true,
      backgroundColor: theme.cardColor,
      title: const Text('Switch group'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in groups)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  key: ValueKey('switch-group-${group.id}'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: group.id == activeGroupId
                          ? colors.primary
                          : theme.dividerColor,
                    ),
                  ),
                  selected: group.id == activeGroupId,
                  selectedTileColor: colors.primaryContainer,
                  selectedColor: colors.onPrimaryContainer,
                  leading: const Icon(Icons.home_outlined),
                  title: Text(group.name),
                  subtitle: Text(group.location),
                  trailing: group.id == activeGroupId
                      ? Icon(Icons.check_circle, color: colors.primary)
                      : const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).pop(group.id),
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
      ],
    );
  }
}
