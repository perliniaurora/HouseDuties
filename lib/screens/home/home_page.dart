import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/adaptive_layout.dart';

import '../../models/home_group.dart';
import '../../models/home_groups_state.dart';
import '../../providers/account_profile_provider.dart';
import '../../providers/home_groups_provider.dart';
import '../../providers/session_providers.dart';
import 'widgets/group_switch_dialog.dart';
import 'widgets/home_greeting_banner.dart';
import 'widgets/household_card.dart';
import 'widgets/house_activity_card.dart';
import 'widgets/pending_shift_requests.dart';

class HomePage extends ConsumerStatefulWidget {
  final HomeGroup? activeGroup;
  final ScrollController scrollController;

  const HomePage({
    super.key,
    required this.activeGroup,
    required this.scrollController,
  });

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  Future<void> _switchGroup() async {
    final state = ref.read(homeGroupsProvider);
    if (state.syncStatus != GroupSyncStatus.ready) return;

    final groups = state.groups.where((group) => group.id.isNotEmpty).toList();
    if (groups.isEmpty) return;

    final id = await showDialog<String>(
      context: context,
      builder: (_) => GroupSwitchDialog(
        groups: groups,
        activeGroupId: state.activeGroup?.id,
      ),
    );
    if (!mounted || id == null) return;

    // A group might have been removed while the dialog was open.
    final latest = ref.read(homeGroupsProvider);
    if (latest.syncStatus != GroupSyncStatus.ready) return;
    for (final group in latest.groups) {
      if (group.id != id) continue;
      if (latest.activeGroup?.id != id) {
        ref.read(homeGroupsProvider.notifier).selectGroup(group);
      }
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This group is no longer available.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final profileName = ref.watch(accountProfileProvider).name.trim();
    final name = profileName.isNotEmpty
        ? profileName
        : ref.watch(currentUserDisplayNameProvider);
    final group = widget.activeGroup;

    final groupsState = ref.watch(homeGroupsProvider);
    final canSwitch =
        groupsState.syncStatus == GroupSyncStatus.ready &&
        groupsState.groups.any((group) => group.id.isNotEmpty);

    return Scrollbar(
      controller: widget.scrollController,
      child: ListView(
        key: const PageStorageKey<String>('home-scroll'),
        controller: widget.scrollController,
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
        children: [
          HomeGreetingBanner(
            name: name,
            groupName: group?.name,
            now: now,
            onSwitch: canSwitch ? _switchGroup : null,
          ),
          if (group == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('Select a group from the menu.'),
            )
          else
            AdaptivePanes(
              stackedGap: 0,
              first: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SectionTitle('Our household'),
                  HouseholdCard(
                    key: ValueKey('household-${group.id}'),
                    groupId: group.id,
                    today: now,
                  ),
                  const SizedBox(height: 20),
                  PendingShiftRequests(
                    key: ValueKey('requests-${group.id}'),
                    groupId: group.id,
                  ),
                ],
              ),
              second: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SectionTitle('House activity'),
                  HouseActivityCard(
                    key: ValueKey('activity-${group.id}'),
                    groupId: group.id,
                    now: now,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    );
  }
}
