import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/home_groups_state.dart';
import '../providers/home_groups_provider.dart';
import '../screens/groups/group_setup_page.dart';

class GroupGate extends ConsumerWidget {
  final Widget Function(Widget home) appBuilder;
  final Widget home;

  const GroupGate({super.key, required this.appBuilder, required this.home});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HomeGroupsState groupsState;
    try {
      groupsState = ref.watch(homeGroupsProvider);
    } catch (_) {
      return KeyedSubtree(
        key: const ValueKey(false),
        child: appBuilder(const GroupSetupPage(status: GroupSyncStatus.failed)),
      );
    }
    final activeId = groupsState.activeGroup?.id;
    final canEnter =
        groupsState.syncStatus == GroupSyncStatus.ready &&
        activeId != null &&
        activeId.isNotEmpty &&
        groupsState.groups.any((group) => group.id == activeId);

    return KeyedSubtree(
      key: ValueKey(canEnter),
      child: appBuilder(
        canEnter ? home : GroupSetupPage(status: groupsState.syncStatus),
      ),
    );
  }
}
