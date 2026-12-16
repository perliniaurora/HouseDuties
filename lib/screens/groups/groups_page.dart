




import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_theme.dart';
import '../../providers.dart';
import 'dialogs/edit_group_dialog.dart';

export '../../providers.dart' show HomeGroup;
part 'groups_page_logic.dart';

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

class _GroupsPageState extends ConsumerState<GroupsPage>
    with _GroupsPageLogic {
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
