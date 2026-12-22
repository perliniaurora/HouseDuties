import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/home_groups_state.dart';
import '../../providers/auth_providers.dart';
import '../../providers/home_groups_provider.dart';
import 'groups_page.dart';
import '../../widgets/adaptive_layout.dart';

class GroupSetupPage extends ConsumerWidget {
  final GroupSyncStatus status;
  final ValueChanged<HomeGroup>? onGroupSelected;

  const GroupSetupPage({super.key, required this.status, this.onGroupSelected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Set up your home'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              try {
                await ref.read(authServiceProvider).logout();
              } catch (_) {
                if (!context.mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not log out.')),
                );
              }
            },
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
        ],
      ),
      body: SafeArea(
        child: switch (status) {
          GroupSyncStatus.loading => const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Checking your groups...'),
              ],
            ),
          ),
          GroupSyncStatus.failed => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 48),
                  const SizedBox(height: 16),
                  const Text(
                    'Could not load your groups. Check your connection.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(homeGroupsProvider),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
          GroupSyncStatus.ready => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Text(
                  ref.watch(homeGroupsProvider).groups.isEmpty
                      ? 'Create or join a group to start using HouseDuties.'
                      : 'Select a home group to continue.',
                ),
              ),
              Expanded(
                child: AdaptiveContent(
                  maxWidth: 840,
                  child: GroupsPage(onGroupSelected: onGroupSelected),
                ),
              ),
            ],
          ),
        },
      ),
    );
  }
}
