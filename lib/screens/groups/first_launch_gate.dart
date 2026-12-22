import 'package:flutter/material.dart';

import '../../services/intro_preferences.dart';
import 'app_intro_page.dart';

/// Only used for a resolved, signed-out session. AuthGate still owns the
/// authentication states, and GroupGate alone owns household membership.
class FirstLaunchGate extends StatefulWidget {
  final IntroPreferences preferences;
  final Widget authScreen;

  const FirstLaunchGate({
    super.key,
    required this.preferences,
    required this.authScreen,
  });

  @override
  State<FirstLaunchGate> createState() => _FirstLaunchGateState();
}

class _FirstLaunchGateState extends State<FirstLaunchGate> {
  bool _saving = false;

  Future<void> _completeIntro() async {
    if (_saving) return;
    _saving = true;
    await widget.preferences.markSeen();
    if (!mounted) return;
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.preferences.hasSeenIntro && !_saving) {
      return widget.authScreen;
    }
    return AppIntroPage(onContinue: _completeIntro);
  }
}
