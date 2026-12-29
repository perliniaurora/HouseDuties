import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/group_members_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/services/sync_service.dart';

const _group = HomeGroup(id: 'group-1', name: 'Casa', location: 'Jesi');

const _emptyIdGroup = HomeGroup(
  id: '',
  name: 'Gruppo senza ID',
  location: 'Jesi',
);

const _member = GroupMember(uid: 'user-1', name: 'Alessia');

class _TestGroups extends HomeGroupsNotifier {
  final HomeGroupsState initialState;

  _TestGroups(this.initialState);

  @override
  HomeGroupsState build() => initialState;
}

class _FakeSyncService implements GroupSyncService {
  Stream<List<GroupMember>> membersStream = Stream.value(const <GroupMember>[]);

  String? addedGroupId;
  String? addedUid;
  String? addedName;
  bool? addedIncludeInMemberUids;
  int upsertCalls = 0;

  String? removedGroupId;
  String? removedUid;
  String? removedName;
  int removeCalls = 0;

  @override
  Stream<List<GroupMember>> watchMembers(String groupId) {
    return membersStream;
  }

  @override
  Future<void> upsertMember({
    required String groupId,
    required String uid,
    required String displayName,
    required bool includeInMemberUids,
  }) async {
    upsertCalls++;
    addedGroupId = groupId;
    addedUid = uid;
    addedName = displayName;
    addedIncludeInMemberUids = includeInMemberUids;
  }

  @override
  Future<void> removeMemberFromGroup({
    required String groupId,
    required String uid,
    required String displayName,
  }) async {
    removeCalls++;
    removedGroupId = groupId;
    removedUid = uid;
    removedName = displayName;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

HomeGroupsState _readyState({List<HomeGroup> groups = const [_group]}) {
  return HomeGroupsState(
    groups: groups,
    activeGroup: groups.isEmpty ? null : groups.first,
    syncStatus: GroupSyncStatus.ready,
  );
}

ProviderContainer _container({
  required _FakeSyncService sync,
  HomeGroupsState? groupsState,
  List<GroupMember>? streamedMembers,
}) {
  final overrides = [
    syncServiceProvider.overrideWithValue(sync),
    homeGroupsProvider.overrideWith(
      () => _TestGroups(groupsState ?? _readyState()),
    ),
  ];

  if (streamedMembers != null) {
    overrides.add(
      groupMembersForGroupProvider(_group.id)
          .overrideWith((ref) => Stream.value(streamedMembers)),
    );
  }

  return ProviderContainer(overrides: overrides);
}

void main() {
  group('GroupMembersNotifier - build', () {
    test('returns an empty map when groups are still loading', () {
      final sync = _FakeSyncService();
      final container = _container(
        sync: sync,
        groupsState: HomeGroupsState(
          groups: const [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.loading,
        ),
      );
      addTearDown(container.dispose);

      expect(container.read(groupMembersProvider), isEmpty);
    });

    test('returns an empty map when there are no groups', () {
      final sync = _FakeSyncService();
      final container = _container(
        sync: sync,
        groupsState: _readyState(groups: const []),
      );
      addTearDown(container.dispose);

      expect(container.read(groupMembersProvider), isEmpty);
    });

    test('ignores groups with an empty ID', () {
      final sync = _FakeSyncService();
      final container = _container(
        sync: sync,
        groupsState: _readyState(groups: const [_emptyIdGroup]),
      );
      addTearDown(container.dispose);

      expect(container.read(groupMembersProvider), isEmpty);
    });

    test('loads members from the group stream', () async {
      final sync = _FakeSyncService();
      final container = _container(
        sync: sync,
        streamedMembers: const [_member],
      );
      addTearDown(container.dispose);

      final subscription = container.listen(groupMembersProvider, (_, _) {});
      addTearDown(subscription.close);

      await container.read(groupMembersForGroupProvider(_group.id).future);

      expect(container.read(groupMembersProvider)[_group.id], const [_member]);
    });
  });

  group('GroupMembersNotifier - addMember', () {
    test('adds a member using the trimmed name', () async {
      final sync = _FakeSyncService();
      final container = _container(sync: sync);
      addTearDown(container.dispose);

      final result = await container
          .read(groupMembersProvider.notifier)
          .addMember(_group, '  Bianca  ');

      expect(result, isTrue);
      expect(sync.upsertCalls, 1);
      expect(sync.addedGroupId, _group.id);
      expect(sync.addedName, 'Bianca');
      expect(sync.addedIncludeInMemberUids, isFalse);
      expect(sync.addedUid, startsWith('local_'));
    });

    test('does not add a member with an empty name', () async {
      final sync = _FakeSyncService();
      final container = _container(sync: sync);
      addTearDown(container.dispose);

      final result = await container
          .read(groupMembersProvider.notifier)
          .addMember(_group, '   ');

      expect(result, isFalse);
      expect(sync.upsertCalls, 0);
    });

    test('does not add a member to a group without an ID', () async {
      final sync = _FakeSyncService();
      final container = _container(sync: sync);
      addTearDown(container.dispose);

      final result = await container
          .read(groupMembersProvider.notifier)
          .addMember(_emptyIdGroup, 'Bianca');

      expect(result, isFalse);
      expect(sync.upsertCalls, 0);
    });

    test('does not add a duplicate member ignoring case and spaces', () async {
      final sync = _FakeSyncService();
      final container = _container(
        sync: sync,
        streamedMembers: const [GroupMember(uid: 'user-1', name: '  Bianca  ')],
      );
      addTearDown(container.dispose);

      final subscription = container.listen(groupMembersProvider, (_, _) {});
      addTearDown(subscription.close);

      await container.read(groupMembersForGroupProvider(_group.id).future);

      final result = await container
          .read(groupMembersProvider.notifier)
          .addMember(_group, ' bianca ');

      expect(result, isFalse);
      expect(sync.upsertCalls, 0);
    });
  });

  group('GroupMembersNotifier - removeMember', () {
    test('removes a member using the correct group and member data', () async {
      final sync = _FakeSyncService();
      final container = _container(sync: sync);
      addTearDown(container.dispose);

      await container
          .read(groupMembersProvider.notifier)
          .removeMember(_group, _member);

      expect(sync.removeCalls, 1);
      expect(sync.removedGroupId, _group.id);
      expect(sync.removedUid, _member.uid);
      expect(sync.removedName, _member.name);
    });

    test('does nothing when the group ID is empty', () async {
      final sync = _FakeSyncService();
      final container = _container(sync: sync);
      addTearDown(container.dispose);

      await container
          .read(groupMembersProvider.notifier)
          .removeMember(_emptyIdGroup, _member);

      expect(sync.removeCalls, 0);
    });

    test('does nothing when the member UID is empty', () async {
      final sync = _FakeSyncService();
      final container = _container(sync: sync);
      addTearDown(container.dispose);

      const memberWithoutUid = GroupMember(uid: '', name: 'Bianca');

      await container
          .read(groupMembersProvider.notifier)
          .removeMember(_group, memberWithoutUid);

      expect(sync.removeCalls, 0);
    });
  });

  group('groupMembersForGroupProvider', () {
    test(
      'groupMembersForGroupProvider subscribes to the requested group stream',
      () async {
        final sync = _FakeSyncService();
        sync.membersStream = Stream.value(const [_member]);

        final container = _container(sync: sync);
        addTearDown(container.dispose);

        final subscription = container.listen(
          groupMembersForGroupProvider(_group.id),
          (_, _) {},
        );
        addTearDown(subscription.close);

        final members = await container.read(
          groupMembersForGroupProvider(_group.id).future,
        );

        expect(members, const [_member]);
      },
    );
  });
}
