part of 'groups_page.dart';

mixin _GroupsPageLogic on ConsumerState<GroupsPage> {
  bool _joiningGroup = false;

  Future<void> addGroup(String name, String location) async {
    if (!mounted || _joiningGroup || name.isEmpty || location.isEmpty) return;

    setState(() => _joiningGroup = true);
    try {
      await ref.read(homeGroupsProvider.notifier).addGroup(name, location);
      if (!mounted) return;
      final newGroup = ref.read(homeGroupsProvider).activeGroup;
      if (newGroup != null) widget.onGroupSelected?.call(newGroup);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not create group. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _joiningGroup = false);
    }
  }

  Future<void> scanGroupQrCode() async {
    final groupId = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const QrScannerPage()));

    if (!mounted || groupId == null) return;

    await _joinGroupWithId(groupId);
  }

  void showGroupQrCode(HomeGroup group) {
    showDialog<void>(
      context: context,
      builder: (_) => GroupQrDialog(group: group),
    );
  }

  Future<void> _joinGroupWithId(String groupId) async {
    if (!mounted || _joiningGroup || groupId.trim().isEmpty) return;

    setState(() => _joiningGroup = true);

    try {
      final ok = await ref
          .read(homeGroupsProvider.notifier)
          .joinGroup(groupId.trim());

      if (!mounted) return;

      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not join group. Check the invite ID or permissions.',
            ),
          ),
        );
        return;
      }

      final joinedGroup = ref.read(homeGroupsProvider).activeGroup;

      if (joinedGroup?.id == groupId.trim()) {
        widget.onGroupSelected?.call(joinedGroup!);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Group joined. Waiting for synchronization.'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not join group. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _joiningGroup = false);
      }
    }
  }

  void selectGroup(HomeGroup group) {
    ref.read(homeGroupsProvider.notifier).selectGroup(group);
    widget.onGroupSelected?.call(group);
  }

  InputDecoration _fieldDecoration({
    required String labelText,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      filled: true,
      fillColor: Theme.of(context).scaffoldBackgroundColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Theme.of(context).dividerColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Theme.of(context).dividerColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 1.5,
        ),
      ),
    );
  }

  Future<void> _showEditGroupDialog(HomeGroup group) async {
    final result = await showDialog<({String name, String location})>(
      context: context,
      builder: (dialogContext) {
        return EditGroupDialog(
          initialName: group.name,
          initialLocation: group.location,
          fieldDecoration: _fieldDecoration,
        );
      },
    );

    if (!mounted || result == null) return;

    try {
      await ref
          .read(homeGroupsProvider.notifier)
          .updateGroup(group, name: result.name, location: result.location);

      if (!mounted) return;
      final updated = ref.read(homeGroupsProvider).activeGroup;
      if (updated != null && updated.id == group.id) {
        widget.onGroupSelected?.call(updated);
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Group updated.')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update group. Check permissions.'),
        ),
      );
    }
  }

  Future<void> _confirmDeleteGroup(HomeGroup group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Delete group',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: Text(
            'Delete "${group.name}"? This will remove shared access '
            'and all group data.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    try {
      await ref.read(homeGroupsProvider.notifier).deleteGroup(group);

      if (!mounted) return;
      final nextActive = ref.read(homeGroupsProvider).activeGroup;
      if (nextActive != null) {
        widget.onGroupSelected?.call(nextActive);
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Deleted "${group.name}".')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete group. Check permissions.'),
        ),
      );
    }
  }

  Future<void> confirmRemoveMember(HomeGroup group, GroupMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Remove roommate',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: Text(
            'Remove ${member.displayName} from ${group.name} '
            'and revoke access to this group?',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    try {
      await ref.read(groupMembersProvider.notifier).removeMember(group, member);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Removed ${member.displayName} from ${group.name}.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not remove roommate. Check group permissions.'),
        ),
      );
    }
  }

  Future<void> showAddGroupDialog() async {
    if (_joiningGroup) return;
    final formKey = GlobalKey<FormState>();
    String name = '';
    String location = '';
    final input = await showDialog<({String name, String location})>(
      context: context,
      builder: (dialogContext) {
        void submit() {
          if (!formKey.currentState!.validate()) return;
          Navigator.of(dialogContext)
              .pop((name: name.trim(), location: location.trim()));
        }

        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'New Home Group',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          scrollable: true,
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  onChanged: (value) => name = value,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a group name.'
                      : null,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  decoration: _fieldDecoration(
                    labelText: 'Group name',
                    hintText: 'e.g. Milan Apartment',
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  onChanged: (value) => location = value,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a location.'
                      : null,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => submit(),
                  decoration: _fieldDecoration(
                    labelText: 'Location',
                    hintText: 'e.g. Milan',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'You will enter this group automatically as its creator.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
              ),
              onPressed: submit,
              child: const Text('Create & Enter'),
            ),
          ],
        );
      },
    );
    if (!mounted || input == null) return;
    await addGroup(input.name, input.location);
  }

  Future<void> showJoinGroupDialog() async {
    if (_joiningGroup) return;
    final formKey = GlobalKey<FormState>();
    String groupId = '';

    final input = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        void submit() {
          if (!formKey.currentState!.validate()) return;
          Navigator.of(dialogContext).pop(groupId.trim());
        }

        return AlertDialog(
          backgroundColor: Theme.of(dialogContext).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Join Home Group'),
          scrollable: true,
          content: Form(
            key: formKey,
            child: TextFormField(
              autofocus: true,
              textInputAction: TextInputAction.done,
              onChanged: (value) => groupId = value,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a group ID.'
                  : null,
              onFieldSubmitted: (_) => submit(),
              decoration: _fieldDecoration(
                labelText: 'Group ID',
                hintText: 'Paste the shared group ID',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: submit, child: const Text('Join')),
          ],
        );
      },
    );
    if (!mounted || input == null) return;
    await _joinGroupWithId(input);
  }
}
