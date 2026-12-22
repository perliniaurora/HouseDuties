import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/group_data.dart';
import '../models/home_group.dart';
import '../models/group_member.dart';
import '../models/home_groups_state.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';

final groupMembersForGroupProvider = StreamProvider.autoDispose
    .family<List<GroupMember>, String>((ref, groupId) {
      return ref.watch(syncServiceProvider).watchMembers(groupId);
    });

// Read all memberships, not only the active group's stream.
class GroupMembersNotifier extends Notifier<GroupMembersMap> {
  @override
  GroupMembersMap build() {
    final ids = ref.watch(
      homeGroupsProvider.select((value) {
        if (value.syncStatus != GroupSyncStatus.ready) return '';
        final ids =
            value.groups
                .map((group) => group.id)
                .where((id) => id.isNotEmpty)
                .toList()
              ..sort();
        return ids.join(',');
      }),
    );
    final result = <String, List<GroupMember>>{};
    if (ids.isEmpty) return result;
    for (final id in ids.split(',')) {
      final stream = ref.watch(groupMembersForGroupProvider(id));
      if (stream.asData != null) result[id] = stream.asData!.value;
    }
    return result;
  }

  Future<bool> addMember(HomeGroup group, String memberName) async {
    final name = memberName.trim();
    if (name.isEmpty || group.id.isEmpty) return false;

    final current = state[group.id] ?? const <GroupMember>[];
    if (current.any(
      (member) => member.name.trim().toLowerCase() == name.toLowerCase(),
    )) {
      return false;
    }

    final memberUid = 'local_${DateTime.now().millisecondsSinceEpoch}';
    await ref
        .read(syncServiceProvider)
        .upsertMember(
          groupId: group.id,
          uid: memberUid,
          displayName: name,
          includeInMemberUids: false,
        );
    return true;
  }

  Future<void> removeMember(HomeGroup group, GroupMember member) async {
    if (group.id.isEmpty || member.uid.isEmpty) return;

    await ref
        .read(syncServiceProvider)
        .removeMemberFromGroup(
          groupId: group.id,
          uid: member.uid,
          displayName: member.name,
        );
  }
}

final groupMembersProvider =
    NotifierProvider<GroupMembersNotifier, GroupMembersMap>(
      GroupMembersNotifier.new,
    );
