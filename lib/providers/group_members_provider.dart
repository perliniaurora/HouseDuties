import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/group_data.dart';
import '../models/home_group.dart';
import '../models/group_member.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';

// GROUP MEMBERS (sincronizzati per gruppo attivo)
class GroupMembersNotifier extends Notifier<GroupMembersMap> {
  StreamSubscription<List<GroupMember>>? _sub;

  @override
  GroupMembersMap build() {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final sync = ref.watch(syncServiceProvider);

    _sub?.cancel();

    if (activeGroup == null || activeGroup.id.isEmpty) {
      return {};
    }

    _sub = sync.watchMembers(activeGroup.id).listen((members) {
      state = {
        ...state,
        activeGroup.id: members,
      };
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    return {};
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
    final updated = [...current, GroupMember(uid: memberUid, name: name)];

    state = {
      ...state,
      group.id: updated,
    };

    await ref.read(syncServiceProvider).upsertMember(
          groupId: group.id,
          uid: memberUid,
          displayName: name,
          includeInMemberUids: false,
        );
    return true;
  }

  Future<void> removeMember(HomeGroup group, GroupMember member) async {
    if (group.id.isEmpty || member.uid.isEmpty) return;

    final current = state[group.id] ?? const <GroupMember>[];
    final updated =
        current.where((item) => item.uid != member.uid).toList();

    state = {
      ...state,
      group.id: updated,
    };

    await ref.read(syncServiceProvider).removeMemberFromGroup(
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
