import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/account_profile_provider.dart';
import '../providers/profile_sharing_provider.dart';
import '../models/home_groups_state.dart';
import '../providers/home_groups_provider.dart';
import '../providers/reminder_settings_provider.dart';
import '../providers/service_providers.dart';
import '../providers/session_providers.dart';
import '../providers/calendar_schedule_provider.dart';
import '../screens/auth/auth_page.dart';
import '../screens/groups/first_launch_gate.dart';
import '../services/intro_preferences.dart';
import '../services/notifications.dart';
import '../services/storage.dart';

import 'group_gate.dart';

// Creates an independent local session for each authenticated user.
class UserSession extends StatefulWidget {
  final String? uid;
  final String name;
  final String email;
  final String avatarCode;
  final Widget Function(Widget home) appBuilder;
  final Widget home;
  final IntroPreferences introPreferences;

  const UserSession({
    super.key,
    required this.uid,
    required this.name,
    required this.email,
    this.avatarCode = '',
    required this.appBuilder,
    required this.home,
    required this.introPreferences,
  });

  @override
  State<UserSession> createState() => _UserSessionState();
}

class _UserSessionState extends State<UserSession> with WidgetsBindingObserver {
  late Future<void> _initialization;

  ProviderContainer? _container;
  Timer? _cleaningRefreshTimer;
  Timer? _weatherRefreshTimer;

  void _refreshWeather() {
    if (!mounted) return;

    final container = _container;

    if (container == null) return;

    container.read(reminderSettingsProvider.notifier).refreshWeatherAlerts();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshWeather();
      _publishProfile();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _initialization = _prepareSession();
  }

  void _publishProfile() {
    final container = _container;
    if (!mounted || container == null) return;
    unawaited(
      container
          .read(profileSharingProvider)
          .publish()
          .catchError(
            (Object error) => debugPrint('Shared profile sync failed: $error'),
          ),
    );
  }

  // Synchronize the Firebase profile with the local LAB 5 profile.
  bool _syncProfile(ProviderContainer container) {
    final name = widget.name.trim();
    final email = widget.email.trim();

    final profile = container.read(accountProfileProvider);

    if (profile.name == name &&
        profile.email == email &&
        profile.avatarCode == widget.avatarCode) {
      return false;
    }

    container
        .read(accountProfileProvider.notifier)
        .updateProfile(name, email, avatarCode: widget.avatarCode);

    return true;
  }

  // Firebase may update the display name after registration.
  // Synchronize the profile without recreating the user's session.
  @override
  void didUpdateWidget(covariant UserSession oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.name == widget.name &&
        oldWidget.email == widget.email &&
        oldWidget.avatarCode == widget.avatarCode) {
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
    await reminders.updateCleaningReminders({});

    if (!mounted) return;

    final uid = widget.uid;

    // No authenticated user: show the login page.
    if (uid == null) {
      return;
    }

    // Existing signed-in installations must not replay the welcome screen
    // after logout. This flag is independent of every account's storage.
    await widget.introPreferences.markSeen();
    if (!mounted) return;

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

      final reminderSettings = container.read(reminderSettingsProvider);

      // Restore reminders previously enabled by this user.
      if (reminderSettings.reminder) {
        final reminderService = container.read(reminderServiceProvider);

        await reminderService.scheduleDaily(
          title: 'HouseDuties',
          body: 'Check your cleaning tasks and schedule.',
        );

        if (!mounted) {
          container.dispose();
          return;
        }

        // The Firebase profile may have changed during initialization.
        _syncProfile(container);

        await container
            .read(reminderSettingsProvider.notifier)
            .refreshCleaningReminders();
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
            .refreshCleaningReminders();
      }

      if (!mounted) {
        container.dispose();
        return;
      }

      _container = container;

      // Publish to pre-existing groups at sign-in and after membership changes,
      // including when a group was just created or joined.
      container.listen<String?>(
        homeGroupsProvider.select((value) {
          if (value.syncStatus != GroupSyncStatus.ready) return null;
          final ids = value.groups.map((group) => group.id).toList()..sort();
          return ids.join(',');
        }),
        (_, next) {
          if (next != null && next.isNotEmpty) _publishProfile();
        },
        fireImmediately: true,
      );

      // Refresh weather alerts when home locations change.
      container.listen<String>(
        homeGroupsProvider.select((value) {
          final locations =
              value.groups
                  .where((group) => group.id.isNotEmpty)
                  .map((group) => '${group.id}:${group.location}')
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
      container.listen<CalendarSchedulesState>(calendarScheduleProvider, (
        previous,
        next,
      ) {
        _cleaningRefreshTimer?.cancel();

        _cleaningRefreshTimer = Timer(
          const Duration(milliseconds: 300),
          () async {
            if (!mounted || !identical(_container, container)) {
              return;
            }

            final settings = container.read(reminderSettingsProvider);
            if (!settings.reminder && !settings.weatherAlerts) {
              return;
            }

            try {
              await container
                  .read(reminderSettingsProvider.notifier)
                  .refreshCleaningReminders();
            } catch (error) {
              debugPrint('Cleaning reminder refresh failed: $error');
            }
          },
        );
      }, fireImmediately: true);
    } catch (error) {
      container.dispose();
      rethrow;
    }
  }

  @override
  void dispose() {
    // Remove the previous user's Riverpod state from memory.
    _cleaningRefreshTimer?.cancel();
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
            const Scaffold(body: Center(child: CircularProgressIndicator())),
          );
        }

        if (snapshot.hasError) {
          return widget.appBuilder(
            Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not initialize your session.'),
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
            FirstLaunchGate(
              preferences: widget.introPreferences,
              authScreen: const AuthPage(),
            ),
          );
        }

        return UncontrolledProviderScope(
          container: _container!,
          child: GroupGate(appBuilder: widget.appBuilder, home: widget.home),
        );
      },
    );
  }
}
