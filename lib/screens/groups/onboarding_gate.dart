import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/home_groups_state.dart';
import '../../providers/home_groups_provider.dart';
import 'onboarding_page.dart';

class OnboardingGate extends ConsumerStatefulWidget {
  final GroupSyncStatus status;
  final Widget child;

  const OnboardingGate({
    super.key,
    required this.status,
    required this.child,
  });

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}



class _OnboardingGateState extends ConsumerState<OnboardingGate> {
  bool _featuresSeen = false;

  @override
  Widget build(BuildContext context) {
    final groupsState = ref.watch(homeGroupsProvider);
    final hasActiveGroup = groupsState.activeGroup != null;

    // Se l'utente ha già un gruppo attivo (e non è in loading iniziale), entra nell'app.
    if (hasActiveGroup && widget.status == GroupSyncStatus.ready) {
      return widget.child;
    }


    return OnboardingPage(
      status: widget.status,
      initialPage: _featuresSeen ? 1 : 0,
      onContinueFromFeatures: () {
        setState(() => _featuresSeen = true);
      },
      onGroupSelected: (_) {

        if (mounted) {
          setState(() {});
        }
      },
    );
  }
}