import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/auth_providers.dart';
import '../services/intro_preferences.dart';
import 'user_session.dart';

// Selects the correct application session based on Firebase Auth.
class AuthGate extends ConsumerWidget {
  final Widget Function(Widget home) appBuilder;
  final Widget home;
  final IntroPreferences introPreferences;

  const AuthGate({
    super.key,
    required this.appBuilder,
    required this.home,
    required this.introPreferences,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    return authState.when(
      loading: () => appBuilder(
        const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      error: (error, stackTrace) => appBuilder(
        Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not restore your session.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    ref.invalidate(authStateProvider);
                  },
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (user) {
        return UserSession(
          key: ValueKey(user?.uid),
          uid: user?.uid,
          name: user?.displayName ?? '',
          email: user?.email ?? '',
          avatarCode: user?.photoURL ?? '',
          appBuilder: appBuilder,
          introPreferences: introPreferences,
          home: home,
        );
      },
    );
  }
}
