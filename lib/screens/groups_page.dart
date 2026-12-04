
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
            child: ListTile(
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
