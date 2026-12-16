part of 'groups_page.dart';

mixin _GroupsPageLogic on ConsumerState<GroupsPage> {
  bool _joiningGroup = false;

  final TextEditingController _nameController = TextEditingController();

  final TextEditingController _locationController = TextEditingController();

  final TextEditingController _joinGroupIdController = TextEditingController();

  Future<void> addGroup() async {
    final name = _nameController.text.trim();
    final location = _locationController.text.trim();

    if (name.isEmpty || location.isEmpty) {
      return;
    }

    await ref.read(homeGroupsProvider.notifier).addGroup(name, location);

    if (!mounted) return;

    final newGroup = ref.read(homeGroupsProvider).activeGroup;

    Navigator.of(context).pop();

    if (newGroup != null) {
      widget.onGroupSelected?.call(newGroup);
    }
  }

  Future<void> joinExistingGroup() async {
    final groupId = _joinGroupIdController.text.trim();

    if (groupId.isEmpty || _joiningGroup) return;

    Navigator.of(context, rootNavigator: true).pop();

    await _joinGroupWithId(groupId);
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

      if (joinedGroup != null) {
        widget.onGroupSelected?.call(joinedGroup);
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

  void showAddGroupDialog() {
    _nameController.clear();
    _locationController.clear();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'New Home Group',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _nameController,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: _fieldDecoration(
                  labelText: 'Group name',
                  hintText: 'e.g. Milan Apartment',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _locationController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => addGroup(),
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
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
              ),
              onPressed: addGroup,
              child: const Text('Create & Enter'),
            ),
          ],
        );
      },
    );
  }

  void showJoinGroupDialog() {
    _joinGroupIdController.clear();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Join Home Group',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: TextField(
            controller: _joinGroupIdController,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => joinExistingGroup(),
            decoration: _fieldDecoration(
              labelText: 'Group ID',
              hintText: 'Paste the shared group ID',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
              ),
              onPressed: joinExistingGroup,
              child: const Text('Join'),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _joinGroupIdController.dispose();
    super.dispose();
  }
}
