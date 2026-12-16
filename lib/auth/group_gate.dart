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
    final groupsState = ref.watch(homeGroupsProvider);

    final canEnter =
        groupsState.syncStatus == GroupSyncStatus.ready &&
        groupsState.groups.isNotEmpty;

    return KeyedSubtree(
      key: ValueKey(canEnter),
      child: appBuilder(
        canEnter ? home : GroupSetupPage(status: groupsState.syncStatus),
      ),
    );
  }
}
