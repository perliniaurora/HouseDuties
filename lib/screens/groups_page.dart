
/*
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

export '../providers.dart' show HomeGroup;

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

  void addGroup() {
    final name = _nameController.text.trim();
    final location = _locationController.text.trim();

    if (name.isEmpty || location.isEmpty) {
      return;
    }

    ref.read(homeGroupsProvider.notifier).addGroup(
          name,
          location,
        );

    final newGroup =
        ref.read(homeGroupsProvider).activeGroup;

    Navigator.of(context).pop();

    if (newGroup != null) {
      widget.onGroupSelected?.call(newGroup);
    }
  }

  void selectGroup(HomeGroup group) {
    ref.read(homeGroupsProvider.notifier).selectGroup(group);

    widget.onGroupSelected?.call(group);
  }

  // Manage roommates using Flutter dialogs and Riverpod
  Future<void> showAddRoommateDialog(HomeGroup group) async {
    String roommateName = '';

    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Add roommate to ${group.name}'),
          content: TextField(
            textCapitalization: TextCapitalization.words,
            onChanged: (value) {
              roommateName = value;
            },
            decoration: const InputDecoration(
              labelText: 'Roommate name',
              border: OutlineInputBorder(),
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
              onPressed: () {
                Navigator.of(dialogContext).pop(
                  roommateName.trim(),
                );
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (!mounted || name == null) {
      return;
    }

    final added = ref
        .read(roommatesProvider.notifier)
        .addRoommate(group, name);

    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a valid, unique roommate name.',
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
          title: const Text('New Home Group'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Group name',
                  hintText: 'e.g. Milan Apartment',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _locationController,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'e.g. Milan',
                  border: OutlineInputBorder(),
                ),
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
              onPressed: addGroup,
              child: const Text('Create'),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groupsState = ref.watch(homeGroupsProvider);
    final roommates = ref.watch(roommatesProvider);

    final groups = groupsState.groups;
    final selectedGroup = groupsState.activeGroup;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'My Groups',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Create or join a shared home group.',
        ),
        const SizedBox(height: 24),

        if (groups.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(
                    Icons.add_home_outlined,
                    size: 64,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'No groups yet.',
                    style: TextStyle(fontSize: 20),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Create a new group to get started.',
                  ),
                ],
              ),
            ),
          ),

        for (final group in groups)
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.home_outlined),
                  title: Text(group.name),
                  subtitle: Text(group.location),
                  trailing: selectedGroup == group
                      ? const Icon(Icons.check_circle)
                      : null,
                  onTap: () {
                    selectGroup(group);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                  ),
                  child: Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${roommates[group.id]?.length ?? 0} roommates',
                      ),
                      TextButton.icon(
                        onPressed: () {
                          showAddRoommateDialog(group);
                        },
                        icon: const Icon(
                          Icons.person_add_outlined,
                        ),
                        label: const Text('Add roommate'),
                      ),
                    ],
                  ),
                ),
                for (final name
                    in roommates[group.id] ?? const <String>[])
                  ListTile(
                    leading: const Icon(
                      Icons.person_outline,
                    ),
                    title: Text(name),
                    trailing: IconButton(
                      tooltip: 'Remove roommate',
                      icon: const Icon(
                        Icons.person_remove_outlined,
                      ),
                      onPressed: () {
                        ref
                            .read(roommatesProvider.notifier)
                            .removeRoommate(group, name);
                      },
                    ),
                  ),
              ],
            ),
          ),

        const SizedBox(height: 16),

        FilledButton.icon(
          onPressed: showAddGroupDialog,
          icon: const Icon(Icons.add),
          label: const Text('Create group'),
        ),
      ],
    );
  }
}
*/

















/*
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

export '../providers.dart' show HomeGroup;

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

/*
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
          content: Text('Group not found. Check the Group ID.'),
        ),
      );
      return;
    }

    final joinedGroup =
        ref.read(homeGroupsProvider).activeGroup;
    if (joinedGroup != null) {
      widget.onGroupSelected?.call(joinedGroup);
    }
  }*/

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

  Future<void> showAddRoommateDialog(HomeGroup group) async {
    String roommateName = '';

    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Add roommate to ${group.name}'),
          content: TextField(
            textCapitalization: TextCapitalization.words,
            onChanged: (value) {
              roommateName = value;
            },
            decoration: const InputDecoration(
              labelText: 'Roommate name',
              border: OutlineInputBorder(),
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
              onPressed: () {
                Navigator.of(dialogContext).pop(
                  roommateName.trim(),
                );
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (!mounted || name == null) {
      return;
    }

    final added = await ref
        .read(roommatesProvider.notifier)
        .addRoommate(group, name);

    if (!mounted) return;

    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a valid, unique roommate name.',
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
          title: const Text('New Home Group'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Group name',
                  hintText: 'e.g. Milan Apartment',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _locationController,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'e.g. Milan',
                  border: OutlineInputBorder(),
                ),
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
              onPressed: addGroup,
              child: const Text('Create'),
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
          title: const Text('Join Home Group'),
          content: TextField(
            controller: _joinGroupIdController,
            decoration: const InputDecoration(
              labelText: 'Group ID',
              hintText: 'Paste the shared group ID',
              border: OutlineInputBorder(),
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
    final roommates = ref.watch(roommatesProvider);

    final groups = groupsState.groups;
    final selectedGroup = groupsState.activeGroup;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'My Groups',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Create or join a shared home group.',
        ),
        const SizedBox(height: 24),

        if (groups.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(
                    Icons.add_home_outlined,
                    size: 64,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'No groups yet.',
                    style: TextStyle(fontSize: 20),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Create a new group or join one with its ID.',
                  ),
                ],
              ),
            ),
          ),

        for (final group in groups)
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.home_outlined),
                  title: Text(group.name),
                  subtitle: Text(group.location),
                  trailing: selectedGroup == group
                      ? const Icon(Icons.check_circle)
                      : null,
                  onTap: () {
                    selectGroup(group);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'ID: ${group.id}',
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy Group ID',
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: group.id),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Group ID copied!'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                  ),
                  child: Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${roommates[group.id]?.length ?? 0} roommates',
                      ),
                      TextButton.icon(
                        onPressed: () {
                          showAddRoommateDialog(group);
                        },
                        icon: const Icon(
                          Icons.person_add_outlined,
                        ),
                        label: const Text('Add roommate'),
                      ),
                    ],
                  ),
                ),
                for (final name
                    in roommates[group.id] ?? const <String>[])
                  ListTile(
                    leading: const Icon(
                      Icons.person_outline,
                    ),
                    title: Text(name),
                    trailing: IconButton(
                      tooltip: 'Remove roommate',
                      icon: const Icon(
                        Icons.person_remove_outlined,
                      ),
                      onPressed: () {
                        ref
                            .read(roommatesProvider.notifier)
                            .removeRoommate(group, name);
                      },
                    ),
                  ),
              ],
            ),
          ),

        const SizedBox(height: 16),

        FilledButton.icon(
          onPressed: showAddGroupDialog,
          icon: const Icon(Icons.add),
          label: const Text('Create group'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: showJoinGroupDialog,
          icon: const Icon(Icons.group_add_outlined),
          label: const Text('Join existing group'),
        ),
      ],
    );
  }
}
*/

















import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

export '../providers.dart' show HomeGroup;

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

  Future<void> showAddRoommateDialog(HomeGroup group) async {
    String roommateName = '';

    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Add roommate to ${group.name}'),
          content: TextField(
            textCapitalization: TextCapitalization.words,
            onChanged: (value) {
              roommateName = value;
            },
            decoration: const InputDecoration(
              labelText: 'Roommate name',
              border: OutlineInputBorder(),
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
              onPressed: () {
                Navigator.of(dialogContext).pop(
                  roommateName.trim(),
                );
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (!mounted || name == null) {
      return;
    }

    final added = await ref
        .read(groupMembersProvider.notifier)
        .addMember(group, name);

    if (!mounted) return;

    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter a valid, unique roommate name.',
          ),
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
          title: const Text('Remove roommate'),
          content: Text(
            'Remove ${member.displayName} from ${group.name} '
            'and revoke access to this group?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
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
          title: const Text('New Home Group'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Group name',
                  hintText: 'e.g. Milan Apartment',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _locationController,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'e.g. Milan',
                  border: OutlineInputBorder(),
                ),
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
              onPressed: addGroup,
              child: const Text('Create'),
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
          title: const Text('Join Home Group'),
          content: TextField(
            controller: _joinGroupIdController,
            decoration: const InputDecoration(
              labelText: 'Group ID',
              hintText: 'Paste the shared group ID',
              border: OutlineInputBorder(),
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

    final groups = groupsState.groups;
    final selectedGroup = groupsState.activeGroup;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'My Groups',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Create or join a shared home group.',
        ),
        const SizedBox(height: 24),

        if (groups.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(
                    Icons.add_home_outlined,
                    size: 64,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'No groups yet.',
                    style: TextStyle(fontSize: 20),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Create a new group or join one with its ID.',
                  ),
                ],
              ),
            ),
          ),

        for (final group in groups)
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.home_outlined),
                  title: Text(group.name),
                  subtitle: Text(group.location),
                  trailing: selectedGroup == group
                      ? const Icon(Icons.check_circle)
                      : null,
                  onTap: () {
                    selectGroup(group);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'ID: ${group.id}',
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy Group ID',
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: group.id),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Group ID copied!'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                  ),
                  child: Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${membersMap[group.id]?.length ?? 0} roommates',
                      ),
                      TextButton.icon(
                        onPressed: () {
                          showAddRoommateDialog(group);
                        },
                        icon: const Icon(
                          Icons.person_add_outlined,
                        ),
                        label: const Text('Add roommate'),
                      ),
                    ],
                  ),
                ),
                for (final member
                    in membersMap[group.id] ?? const <GroupMember>[])
                  ListTile(
                    leading: const Icon(
                      Icons.person_outline,
                    ),
                    title: Text(member.displayName),
                    trailing: IconButton(
                      tooltip: 'Remove roommate',
                      icon: const Icon(
                        Icons.person_remove_outlined,
                      ),
                      onPressed: () {
                        confirmRemoveMember(group, member);
                      },
                    ),
                  ),
              ],
            ),
          ),

        const SizedBox(height: 16),

        FilledButton.icon(
          onPressed: showAddGroupDialog,
          icon: const Icon(Icons.add),
          label: const Text('Create group'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: showJoinGroupDialog,
          icon: const Icon(Icons.group_add_outlined),
          label: const Text('Join existing group'),
        ),
      ],
    );
  }
}