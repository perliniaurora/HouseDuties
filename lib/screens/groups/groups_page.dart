




import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_theme.dart';
import '../../providers.dart';

export '../../providers.dart' show HomeGroup;

class GroupsPage extends ConsumerStatefulWidget {
  final ValueChanged<HomeGroup>? onGroupSelected;

  const GroupsPage({
    super.key,
    this.onGroupSelected,
  });

  @override
  ConsumerState<GroupsPage> createState() =>
      _GroupsPageState();
}

class _GroupsPageState extends ConsumerState<GroupsPage> {
  final TextEditingController _nameController =
      TextEditingController();

  final TextEditingController _locationController =
      TextEditingController();

  final TextEditingController _joinGroupIdController =
      TextEditingController();

  Future<void> addGroup() async {
    final name = _nameController.text.trim();
    final location = _locationController.text.trim();

    if (name.isEmpty || location.isEmpty) {
      return;
    }

    await ref.read(homeGroupsProvider.notifier).addGroup(
          name,
          location,
        );

    if (!mounted) return;

    final newGroup =
        ref.read(homeGroupsProvider).activeGroup;

    Navigator.of(context).pop();

    if (newGroup != null) {
      widget.onGroupSelected?.call(newGroup);
    }
  }

  Future<void> joinExistingGroup() async {
    final groupId = _joinGroupIdController.text.trim();
    if (groupId.isEmpty) return;

    final ok = await ref
        .read(homeGroupsProvider.notifier)
        .joinGroup(groupId);

    if (!mounted) return;

    Navigator.of(context).pop();

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not join group. Check the ID or permissions.'),
        ),
      );
      return;
    }

    final joinedGroup =
        ref.read(homeGroupsProvider).activeGroup;
    if (joinedGroup != null) {
      widget.onGroupSelected?.call(joinedGroup);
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
      fillColor: AppTheme.creamBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppTheme.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppTheme.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppTheme.sageAccent,
          width: 1.5,
        ),
      ),
    );
  }

  Future<void> _showEditGroupDialog(HomeGroup group) async {
    final result = await showDialog<({String name, String location})>(
      context: context,
      builder: (dialogContext) {
        return _EditGroupDialog(
          initialName: group.name,
          initialLocation: group.location,
          fieldDecoration: _fieldDecoration,
        );
      },
    );

    if (!mounted || result == null) return;

    try {
      await ref.read(homeGroupsProvider.notifier).updateGroup(
            group,
            name: result.name,
            location: result.location,
          );

      if (!mounted) return;
      final updated = ref.read(homeGroupsProvider).activeGroup;
      if (updated != null && updated.id == group.id) {
        widget.onGroupSelected?.call(updated);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Group updated.')),
      );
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
          backgroundColor: AppTheme.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Delete group',
            style: TextStyle(color: AppTheme.inkDark),
          ),
          content: Text(
            'Delete "${group.name}"? This will remove shared access '
            'and all group data.',
            style: const TextStyle(color: AppTheme.inkMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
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

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted "${group.name}".')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete group. Check permissions.'),
        ),
      );
    }
  }

  Future<void> confirmRemoveMember(
    HomeGroup group,
    GroupMember member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Remove roommate',
            style: TextStyle(color: AppTheme.inkDark),
          ),
          content: Text(
            'Remove ${member.displayName} from ${group.name} '
            'and revoke access to this group?',
            style: const TextStyle(color: AppTheme.inkMuted),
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
                backgroundColor: Colors.red,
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
      await ref
          .read(groupMembersProvider.notifier)
          .removeMember(group, member);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Removed ${member.displayName} from ${group.name}.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not remove roommate. Check group permissions.',
          ),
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
          backgroundColor: AppTheme.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'New Home Group',
            style: TextStyle(color: AppTheme.inkDark),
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
              const Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 16,
                    color: AppTheme.sageAccent,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'You will enter this group automatically as its creator.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.inkMuted,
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
                backgroundColor: AppTheme.sageAccent,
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
          backgroundColor: AppTheme.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Join Home Group',
            style: TextStyle(color: AppTheme.inkDark),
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
                backgroundColor: AppTheme.sageAccent,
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

  @override
  Widget build(BuildContext context) {
    final groupsState = ref.watch(homeGroupsProvider);
    final membersMap = ref.watch(groupMembersProvider);
    final currentUid = ref.watch(currentUserIdProvider);

    final groups = groupsState.groups;
    final selectedGroup = groupsState.activeGroup;

    return ColoredBox(
      color: AppTheme.creamBg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          const Text(
            'My Groups',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Create a home or join one using an invite ID.',
            style: TextStyle(
              fontSize: 15,
              color: AppTheme.inkMuted,
            ),
          ),
          const SizedBox(height: 14),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.sageAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: showAddGroupDialog,
                icon: const Icon(Icons.add, size: 20),
                label: const Text(
                  'Create group',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppTheme.cardBg,
                  foregroundColor: AppTheme.inkDark,
                  side: const BorderSide(color: AppTheme.cardBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: showJoinGroupDialog,
                icon: const Icon(
                  Icons.link,
                  size: 20,
                  color: AppTheme.sageAccent,
                ),
                label: const Text(
                  'Join with ID',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          if (groups.isEmpty)
            Card(
              color: AppTheme.cardBg,
              elevation: 0,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: AppTheme.cardBorder),
              ),
              child: const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.add_home_outlined,
                      size: 44,
                      color: AppTheme.sageAccent,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No groups yet',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Create a new group (you will enter automatically) or join one with a shared Group ID.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          for (final group in groups) ...[
            Builder(
              builder: (context) {
                final isSelected = selectedGroup == group;
                final members =
                    membersMap[group.id] ?? const <GroupMember>[];

                return Card(
                  color: AppTheme.cardBg,
                  elevation: 0,
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: isSelected
                          ? AppTheme.sageAccent
                          : AppTheme.cardBorder,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                        onTap: () => selectGroup(group),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            18,
                            16,
                            10,
                            12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDE8DF),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.home_outlined,
                                  size: 22,
                                  color: AppTheme.sageAccent,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      group.name,
                                      style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.inkDark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.location_on_outlined,
                                          size: 14,
                                          color: AppTheme.inkMuted,
                                        ),
                                        const SizedBox(width: 3),
                                        Flexible(
                                          child: Text(
                                            group.location,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: AppTheme.inkMuted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (isSelected)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDDF0E2),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_circle,
                                        size: 14,
                                        color: Color(0xFF3E7A4D),
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Active',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF3E7A4D),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEDE8DF),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'Enter',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.inkDark,
                                    ),
                                  ),
                                ),
                              PopupMenuButton<String>(
                                color: AppTheme.cardBg,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(
                                    color: AppTheme.cardBorder,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.more_vert,
                                  size: 20,
                                  color: AppTheme.inkMuted,
                                ),
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    _showEditGroupDialog(group);
                                  } else if (value == 'delete') {
                                    _confirmDeleteGroup(group);
                                  }
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: AppTheme.sageAccent,
                                        ),
                                        SizedBox(width: 10),
                                        Text(
                                          'Edit group',
                                          style: TextStyle(
                                            color: AppTheme.inkDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                          color: Colors.red,
                                        ),
                                        SizedBox(width: 10),
                                        Text(
                                          'Delete group',
                                          style: TextStyle(
                                            color: Colors.red,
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
                      ),

                      // GROUP INVITE ID BAR
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.creamBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.key_outlined,
                                size: 15,
                                color: AppTheme.sageAccent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Invite ID: ${group.id}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.inkMuted,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Copy Group ID',
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(6),
                                icon: const Icon(
                                  Icons.copy,
                                  size: 16,
                                  color: AppTheme.sageAccent,
                                ),
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: group.id),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Invite ID copied! Share it with your roommates.',
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),

                      const Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: AppTheme.cardBorder,
                      ),

                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                        child: Text(
                          'Members (${members.length})',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ),

                      if (members.isEmpty)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(18, 4, 18, 12),
                          child: Text(
                            'You are in this group. Share the Invite ID so others can join.',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        )
                      else
                        for (final member in members)
                          ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.only(
                              left: 18,
                              right: 8,
                            ),
                            leading: Icon(
                              member.uid == currentUid
                                  ? Icons.verified_user_outlined
                                  : Icons.person_outline,
                              size: 20,
                              color: AppTheme.sageAccent,
                            ),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    member.displayName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.inkDark,
                                    ),
                                  ),
                                ),
                                if (member.uid == currentUid) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEDE8DF),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'You',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.inkMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            trailing: member.uid == currentUid
                                ? null
                                : IconButton(
                                    tooltip: 'Remove roommate',
                                    icon: const Icon(
                                      Icons.person_remove_outlined,
                                      size: 20,
                                      color: Colors.red,
                                    ),
                                    onPressed: () {
                                      confirmRemoveMember(group, member);
                                    },
                                  ),
                          ),

                      const Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: AppTheme.cardBorder,
                      ),

                      // INFO NOTE REPLACING "ADD ROOMMATE"
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.info_outline,
                              size: 16,
                              color: AppTheme.sageAccent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isSelected
                                    ? 'Roommates join using the Invite ID above. As creator, you enter automatically without an invite.'
                                    : 'Roommates join using the Invite ID above. Tap this card to enter directly without an invite.',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _EditGroupDialog extends StatefulWidget {
  final String initialName;
  final String initialLocation;
  final InputDecoration Function({
    required String labelText,
    String? hintText,
  }) fieldDecoration;

  const _EditGroupDialog({
    required this.initialName,
    required this.initialLocation,
    required this.fieldDecoration,
  });

  @override
  State<_EditGroupDialog> createState() => _EditGroupDialogState();
}

class _EditGroupDialogState extends State<_EditGroupDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _locationCtrl;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _locationCtrl = TextEditingController(text: widget.initialLocation);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: const Text(
        'Edit group',
        style: TextStyle(color: AppTheme.inkDark),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameCtrl,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: widget.fieldDecoration(
                labelText: 'Group name',
                hintText: 'e.g. Milan Apartment',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _locationCtrl,
              textInputAction: TextInputAction.done,
              decoration: widget.fieldDecoration(
                labelText: 'Location',
                hintText: 'e.g. Milan',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Enter a location'
                  : null,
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
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.sageAccent,
          ),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop((
              name: _nameCtrl.text.trim(),
              location: _locationCtrl.text.trim(),
            ));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}