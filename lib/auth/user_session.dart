import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/home_groups_state.dart';
import '../providers/account_profile_provider.dart';
import '../providers/profile_sharing_provider.dart';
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

class UserSession extends StatefulWidget {
  final String? uid;
  final String name;
  final String email;
  final String avatarCode;
  final Widget Function(Widget home) appBuilder;
  final Widget home;
  final IntroPreferences introPreferences;
  final ReminderService? reminderService;

  // Allows tests to create a ProviderContainer with custom providers.
  final ProviderContainer Function(
    AppStorage storage,
    String uid,
    String displayName,
    ReminderService reminders,
  )?
  containerFactory;

  const UserSession({
    super.key,
    required this.uid,
    required this.name,
    required this.email,
    this.avatarCode = '',
    required this.appBuilder,
    required this.home,
    required this.introPreferences,
    this.reminderService,
    this.containerFactory,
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
    final reminders = widget.reminderService ?? ReminderService();

    await reminders.cancel();
    await reminders.cancelGeneralRainAlerts();
    await reminders.updateCleaningReminders({});

    if (!mounted) return;

    final uid = widget.uid;


    if (uid == null) {
      return;
    }

    await widget.introPreferences.markSeen();

    if (!mounted) return;

    // Restore local data for the authenticated user.
    final storage = await AppStorage.openForUser(uid);

    if (!mounted) return;

    final container =
        widget.containerFactory?.call(
          storage,
          uid,
          widget.name.trim(),
          reminders,
        ) ??
        ProviderContainer(
          retry: (retryCount, error) => null,
          overrides: [
            storageProvider.overrideWithValue(storage),
            currentUserIdProvider.overrideWithValue(uid),
            currentUserDisplayNameProvider.overrideWithValue(
              widget.name.trim(),
            ),
            reminderServiceProvider.overrideWithValue(reminders),
          ],
        );

    try {

      _syncProfile(container);

      final reminderSettings = container.read(reminderSettingsProvider);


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

        _syncProfile(container);

        await container
            .read(reminderSettingsProvider.notifier)
            .refreshCleaningReminders();
      }

      if (!mounted) {
        container.dispose();
        return;
      }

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

      container.listen<String?>(
        homeGroupsProvider.select((value) {
          if (value.syncStatus != GroupSyncStatus.ready) {
            return null;
          }

          final ids = value.groups.map((group) => group.id).toList()..sort();

          return ids.join(',');
        }),
        (_, next) {
          if (next != null && next.isNotEmpty) {
            _publishProfile();
          }
        },
        fireImmediately: true,
      );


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
