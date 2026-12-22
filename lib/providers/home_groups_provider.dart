import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/home_group.dart';
import '../models/home_groups_state.dart';
import 'account_profile_provider.dart';
import 'service_providers.dart';
import 'session_providers.dart';

// HOME GROUPS NOTIFIER (sincronizzato con Firestore)
class HomeGroupsNotifier extends Notifier<HomeGroupsState> {
  // A join is not a loaded group until the server membership stream sees it.
  String? _pendingJoinId;

  @override
  HomeGroupsState build() {
    _pendingJoinId = null;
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

            final pendingJoin = _pendingJoinId;
            if (pendingJoin != null) {
              for (final group in groups) {
                if (group.id == pendingJoin) {
                  nextActive = group;
                  _pendingJoinId = null;
                  break;
                }
              }
            }

            if (nextActive == null && currentActive != null) {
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
    if (state.syncStatus != GroupSyncStatus.ready) {
      throw StateError('Groups are not ready. Please try again.');
    }

    _pendingJoinId = null;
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

    if (!ref.mounted) return;
    final updatedGroups = [
      for (final g in state.groups)
        if (g.id != created.id) g,
      created,
    ];

    state = HomeGroupsState(groups: updatedGroups, activeGroup: created);
  }

  Future<bool> joinGroup(String groupId) async {
    final trimmedId = groupId.trim();
    if (trimmedId.isEmpty || state.syncStatus != GroupSyncStatus.ready) {
      return false;
    }

    final uid = ref.read(currentUserIdProvider);
    final profileName = ref.read(accountProfileProvider).name;
    final displayName = profileName.isNotEmpty
        ? profileName
        : ref.read(currentUserDisplayNameProvider);

    _pendingJoinId = trimmedId;
    bool ok;
    try {
      ok = await ref
          .read(syncServiceProvider)
          .joinGroupById(
            groupId: trimmedId,
            uid: uid,
            displayName: displayName,
          );
    } catch (_) {
      if (ref.mounted && _pendingJoinId == trimmedId) {
        _pendingJoinId = null;
      }
      rethrow;
    }

    if (!ref.mounted) return false;
    if (!ok) {
      if (_pendingJoinId == trimmedId) _pendingJoinId = null;
      return false;
    }

    // The stream may have delivered the group before the write completes.
    // In that case select the actual group, not a name/location placeholder.
    if (_pendingJoinId == trimmedId &&
        state.syncStatus == GroupSyncStatus.ready) {
      for (final group in state.groups) {
        if (group.id == trimmedId) {
          selectGroup(group);
          break;
        }
      }
    }
    // Otherwise the next server snapshot selects the joined group.
    return true;
  }

  void selectGroup(HomeGroup group) {
    if (state.syncStatus != GroupSyncStatus.ready) return;
    for (final current in state.groups) {
      if (current.id != group.id) continue;
      _pendingJoinId = null;
      state = HomeGroupsState(groups: state.groups, activeGroup: current);
      return;
    }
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
