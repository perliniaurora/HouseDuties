import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/home_group.dart';
import '../models/home_groups_state.dart';
import 'account_profile_provider.dart';
import 'service_providers.dart';
import 'session_providers.dart';

// HOME GROUPS NOTIFIER (sincronizzato con Firestore)
class HomeGroupsNotifier extends Notifier<HomeGroupsState> {
  @override
  HomeGroupsState build() {
    final storage = ref.watch(storageProvider);
    final sync = ref.watch(syncServiceProvider);
    final uid = ref.watch(currentUserIdProvider);

    listenSelf((previous, next) => storage.write('homeGroups', next.toJson()));

    void markSyncFailed() {
      state = HomeGroupsState(
        groups: state.groups,
        activeGroup: state.activeGroup,
        syncStatus: GroupSyncStatus.failed,
      );
    }

    final initialSyncTimer = Timer(const Duration(seconds: 15), markSyncFailed);

    final subscription = sync
        .watchGroupsForUser(uid)
        .listen(
          (groups) {
            initialSyncTimer.cancel();

            final currentActive = state.activeGroup;
            HomeGroup? nextActive;

            if (currentActive != null) {
              for (final group in groups) {
                if (group.id == currentActive.id) {
                  nextActive = group;
                  break;
                }
              }
            }

            nextActive ??= groups.isNotEmpty ? groups.first : null;

            final sameGroups =
                state.groups.length == groups.length &&
                [
                  for (int i = 0; i < groups.length; i++)
                    state.groups[i].id == groups[i].id &&
                        state.groups[i].name == groups[i].name &&
                        state.groups[i].location == groups[i].location,
                ].every((same) => same);

            final sameActive =
                state.activeGroup?.id == nextActive?.id &&
                state.activeGroup?.name == nextActive?.name &&
                state.activeGroup?.location == nextActive?.location;

            if (sameGroups &&
                sameActive &&
                state.syncStatus == GroupSyncStatus.ready) {
              return;
            }

            state = HomeGroupsState(
              groups: groups,
              activeGroup: nextActive,
              syncStatus: GroupSyncStatus.ready,
            );
          },
          onError: (Object error, StackTrace stackTrace) {
            initialSyncTimer.cancel();
            markSyncFailed();
          },
        );

    ref.onDispose(() {
      initialSyncTimer.cancel();
      unawaited(subscription.cancel());
    });

    final saved = storage.read('homeGroups');

    if (saved is Map<String, dynamic>) {
      return HomeGroupsState.fromJson(saved);
    }

    return const HomeGroupsState(
      groups: [],
      activeGroup: null,
      syncStatus: GroupSyncStatus.loading,
    );
  }

  Future<void> addGroup(String name, String location) async {
    final groupName = name.trim();
    final groupLocation = location.trim();
    if (groupName.isEmpty || groupLocation.isEmpty) return;

    final uid = ref.read(currentUserIdProvider);
    final profileName = ref.read(accountProfileProvider).name;
    final displayName = profileName.isNotEmpty
        ? profileName
        : ref.read(currentUserDisplayNameProvider);

    final created = await ref
        .read(syncServiceProvider)
        .createGroup(
          uid: uid,
          name: groupName,
          location: groupLocation,
          creatorDisplayName: displayName,
        );

    final updatedGroups = [
      for (final g in state.groups)
        if (g.id != created.id) g,
      created,
    ];

    state = HomeGroupsState(groups: updatedGroups, activeGroup: created);
  }

  Future<bool> joinGroup(String groupId) async {
    final uid = ref.read(currentUserIdProvider);
    final profileName = ref.read(accountProfileProvider).name;
    final displayName = profileName.isNotEmpty
        ? profileName
        : ref.read(currentUserDisplayNameProvider);

    final ok = await ref
        .read(syncServiceProvider)
        .joinGroupById(groupId: groupId, uid: uid, displayName: displayName);

    if (ok) {
      final trimmedId = groupId.trim();
      HomeGroup? matchedGroup;
      for (final g in state.groups) {
        if (g.id == trimmedId) {
          matchedGroup = g;
          break;
        }
      }

      state = HomeGroupsState(
        groups: state.groups,
        activeGroup:
            matchedGroup ?? HomeGroup(id: trimmedId, name: '', location: ''),
      );
    }

    return ok;
  }

  void selectGroup(HomeGroup group) {
    state = HomeGroupsState(groups: state.groups, activeGroup: group);
  }

  Future<void> updateGroup(
    HomeGroup group, {
    required String name,
    required String location,
  }) async {
    final groupName = name.trim();
    final groupLocation = location.trim();
    if (groupName.isEmpty || groupLocation.isEmpty || group.id.isEmpty) {
      return;
    }

    await ref
        .read(syncServiceProvider)
        .updateGroup(
          groupId: group.id,
          name: groupName,
          location: groupLocation,
        );

    final updatedGroup = HomeGroup(
      id: group.id,
      name: groupName,
      location: groupLocation,
    );

    final updatedGroups = [
      for (final g in state.groups)
        if (g.id == group.id) updatedGroup else g,
    ];

    state = HomeGroupsState(
      groups: updatedGroups,
      activeGroup: state.activeGroup?.id == group.id
          ? updatedGroup
          : state.activeGroup,
    );
  }

  Future<void> deleteGroup(HomeGroup group) async {
    if (group.id.isEmpty) return;

    await ref.read(syncServiceProvider).deleteGroup(group.id);

    final remainingGroups = state.groups
        .where((g) => g.id != group.id)
        .toList();

    final nextActive = state.activeGroup?.id == group.id
        ? (remainingGroups.isNotEmpty ? remainingGroups.first : null)
        : state.activeGroup;

    state = HomeGroupsState(groups: remainingGroups, activeGroup: nextActive);
  }
}

final homeGroupsProvider =
    NotifierProvider<HomeGroupsNotifier, HomeGroupsState>(
      HomeGroupsNotifier.new,
    );
