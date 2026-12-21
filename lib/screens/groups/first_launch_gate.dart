import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/home_groups_state.dart';
import '../../providers/auth_providers.dart';
import '../../providers/home_groups_provider.dart';
import '../../providers/service_providers.dart';
import 'app_intro_page.dart';
import 'group_setup_page.dart';

class FirstLaunchGate extends ConsumerStatefulWidget {
  final Widget authScreen;
  final Widget homeScreen;

  const FirstLaunchGate({
    super.key,
    required this.authScreen,
    required this.homeScreen,
  });

  @override
  ConsumerState<FirstLaunchGate> createState() => _FirstLaunchGateState();
}

class _FirstLaunchGateState extends ConsumerState<FirstLaunchGate> {
  static const _introSeenKey = 'intro_features_seen';
  bool _introDismissedInSession = false;

  bool _hasSeenIntro() {
    if (_introDismissedInSession) return true;
    try {
      return ref.read(storageProvider).read(_introSeenKey) == true;
    } catch (_) {
      return false;
    }
  }

  void _completeIntro() {
    _introDismissedInSession = true;
    try {
      ref.read(storageProvider).write(_introSeenKey, true);
    } catch (_) {}
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final user =
        authState.asData?.value ?? ref.read(authServiceProvider).currentUser;

    // Step 1 & 2: Features -> Login / Registrazione
    if (user == null) {
      if (!_hasSeenIntro()) {
        return AppIntroPage(onContinue: _completeIntro);
      }
      return widget.authScreen;
    }

    _introDismissedInSession = true;

    // Step 3: Gruppo obbligatorio (protetto da errori transitori del provider)
    HomeGroupsState? groupsState;
    Object? groupsError;

    try {
      groupsState = ref.watch(homeGroupsProvider);
    } catch (error) {
      groupsError = error;
    }

    if (groupsError != null || groupsState == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  'Syncing your household...',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () {
                    ref.invalidate(homeGroupsProvider);
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (groupsState.activeGroup == null) {
      return GroupSetupPage(
        status: GroupSyncStatus.ready,
        onGroupSelected: (_) {
          if (mounted) setState(() {});
        },
      );
    }

    // Step 4: Home
    return widget.homeScreen;
  }
}