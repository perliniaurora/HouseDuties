import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_providers.dart';
import 'notifications.dart';
import 'providers.dart';
import 'storage.dart';
import 'screens/auth_page.dart';

// Selects the correct application session based on Firebase Auth.
class AuthGate extends ConsumerWidget {
  final Widget Function(Widget home) appBuilder;
  final Widget home;

  const AuthGate({
    super.key,
    required this.appBuilder,
    required this.home,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    return authState.when(
      loading: () => appBuilder(
        const Scaffold(
          body: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      error: (error, stackTrace) => appBuilder(
        Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Could not restore your session.',
                ),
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
        return _UserSession(
          key: ValueKey(user?.uid),
          uid: user?.uid,
          name: user?.displayName ?? '',
          email: user?.email ?? '',
          appBuilder: appBuilder,
          home: home,
        );
      },
    );
  }
}

// Creates an independent local session for each authenticated user.
class _UserSession extends StatefulWidget {
  final String? uid;
  final String name;
  final String email;
  final Widget Function(Widget home) appBuilder;
  final Widget home;

  const _UserSession({
    super.key,
    required this.uid,
    required this.name,
    required this.email,
    required this.appBuilder,
    required this.home,
  });

  @override
  State<_UserSession> createState() => _UserSessionState();
}

class _UserSessionState extends State<_UserSession>
    with WidgetsBindingObserver {
  late Future<void> _initialization;

  ProviderContainer? _container;
  Timer? _weeklyRefreshTimer;
  Timer? _weatherRefreshTimer;

  void _refreshWeather() {
    if (!mounted) return;

    final container = _container;

    if (container == null) return;

    container
        .read(reminderSettingsProvider.notifier)
        .refreshWeatherAlerts();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshWeather();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _initialization = _prepareSession();
  }

  // Synchronize the Firebase profile with the local LAB 5 profile.
  bool _syncProfile(ProviderContainer container) {
    final name = widget.name.trim();
    final email = widget.email.trim();

    final profile = container.read(accountProfileProvider);

    if (profile.name == name && profile.email == email) {
      return false;
    }

    container
        .read(accountProfileProvider.notifier)
        .updateProfile(name, email);

    return true;
  }

  // Firebase may update the display name after registration.
  // Synchronize the profile without recreating the user's session.
  @override
  void didUpdateWidget(covariant _UserSession oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.name == widget.name &&
        oldWidget.email == widget.email) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final container = _container;

      if (container == null) return;

      _syncProfile(container);
    });
  }

  Future<void> _prepareSession() async {
    // Remove reminders belonging to the previous session.
    final reminders = ReminderService();

    await reminders.cancel();
    await reminders.cancelGeneralRainAlerts();
    await reminders.updateWeeklyReminders({});

    if (!mounted) return;

    final uid = widget.uid;

    // No authenticated user: show the login page.
    if (uid == null) {
      return;
    }

/*
    // LAB 5: restore local data for the authenticated user.
    final storage = await AppStorage.openForUser(uid);

    if (!mounted) return;

    // Keep Riverpod state independent for each user.
    final container = ProviderContainer(
      retry: (retryCount, error) => null,
      overrides: [
        storageProvider.overrideWithValue(storage),
      ],
    );
    */



    // LAB 5: restore local data for the authenticated user.
    final storage = await AppStorage.openForUser(uid);

    if (!mounted) return;

    // Keep Riverpod state independent for each user.
    final container = ProviderContainer(
      retry: (retryCount, error) => null,
      overrides: [
        storageProvider.overrideWithValue(storage),
        currentUserIdProvider.overrideWithValue(uid),
        currentUserDisplayNameProvider.overrideWithValue(widget.name.trim()),
      ],
    );

    try {
      // Synchronize the authenticated user's personal details.
      _syncProfile(container);

      final reminderSettings =
          container.read(reminderSettingsProvider);

      // Restore reminders previously enabled by this user.
      if (reminderSettings.reminder) {
        final reminderService =
            container.read(reminderServiceProvider);

        await reminderService.scheduleDaily(
          title: 'HouseDuties',
          body: 'Check your cleaning tasks and weekly schedule.',
        );

        if (!mounted) {
          container.dispose();
          return;
        }

        // The Firebase profile may have changed during initialization.
        _syncProfile(container);

        await container
            .read(reminderSettingsProvider.notifier)
            .refreshWeeklyCleaningReminders();
      }

      if (!mounted) {
        container.dispose();
        return;
      }

      // Make sure the latest Firebase profile is available.
      final profileChanged = _syncProfile(container);

      if (profileChanged && reminderSettings.reminder) {
        await container
            .read(reminderSettingsProvider.notifier)
            .refreshWeeklyCleaningReminders();
      }

      if (!mounted) {
        container.dispose();
        return;
      }

      _container = container;

      // Refresh weather alerts when home locations change.
      container.listen<String>(
        homeGroupsProvider.select((value) {
          final locations = value.groups
              .where((group) => group.id.isNotEmpty)
              .map((group) =>
                  '${group.id}:${group.location}')
              .toList()
            ..sort();

          return locations.join('|');
        }),
        (previous, next) {
          _refreshWeather();
        },
        fireImmediately: true,
      );

      // Refresh forecasts while the app is running.
      _weatherRefreshTimer?.cancel();

      _weatherRefreshTimer = Timer.periodic(
        const Duration(minutes: 15),
        (_) => _refreshWeather(),
      );

      // Refresh local reminders when shared schedules change.
      container.listen<GroupScheduleMap>(
        weeklyScheduleProvider,
        (previous, next) {
          _weeklyRefreshTimer?.cancel();

          _weeklyRefreshTimer = Timer(
            const Duration(milliseconds: 300),
            () async {
              if (!mounted || !identical(_container, container)) {
                return;
              }

              if (!container.read(reminderSettingsProvider).reminder) {
                return;
              }

              try {
                await container
                    .read(reminderSettingsProvider.notifier)
                    .refreshWeeklyCleaningReminders();
              } catch (error) {
                debugPrint('Weekly reminder refresh failed: $error');
              }
            },
          );
        },
        fireImmediately: true,
      );
    } catch (error) {
      container.dispose();
      rethrow;
    }
  }

  @override
  void dispose() {
    // Remove the previous user's Riverpod state from memory.
    _weeklyRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _weatherRefreshTimer?.cancel();
    _container?.dispose();

    super.dispose();
  }

  void _retry() {
    setState(() {
      _initialization = _prepareSession();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return widget.appBuilder(
            const Scaffold(
              body: Center(
                child: CircularProgressIndicator(),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return widget.appBuilder(
            Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Could not initialize your session.',
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _retry,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (widget.uid == null) {
          return widget.appBuilder(
            const AuthPage(),
          );
        }

        return UncontrolledProviderScope(
          container: _container!,
          child: widget.appBuilder(widget.home),
        );
      },
    );
  }
}