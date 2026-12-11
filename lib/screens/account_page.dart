import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../auth_providers.dart';
import '../providers.dart';

class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key});

  @override
  ConsumerState<AccountPage> createState() =>
      _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage> {
  final _formKey = GlobalKey<FormState>();

  String _name = '';

  bool _updatingReminder = false;
  bool _savingProfile = false;
  bool _loggingOut = false;

  bool get _busy =>
      _updatingReminder || _savingProfile || _loggingOut;

  // Update the authenticated user's profile.
  Future<void> _saveProfile() async {
    if (_busy) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    _formKey.currentState!.save();

    setState(() {
      _savingProfile = true;
    });

    try {
      final authService = ref.read(authServiceProvider);

      final user = authService.currentUser;

      if (user == null) {
        throw StateError('No authenticated user.');
      }

      // Update the user's name in Firebase Authentication.
      await authService.updateName(_name);

      if (!mounted) return;

      // Preserve the local profile used by LAB 5 reminders.
      ref.read(accountProfileProvider.notifier).updateProfile(
        _name,
        user.email ?? '',
      );

      try {
        if (ref.read(reminderSettingsProvider).reminder) {
          await ref
              .read(reminderSettingsProvider.notifier)
              .refreshWeeklyCleaningReminders();
        }
      } catch (error) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Profile saved, but reminders could not be updated.',
            ),
          ),
        );

        return;
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully.'),
        ),
      );
    } on FirebaseAuthException catch (error) {
      debugPrint('PROFILE ERROR: ${error.code}');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not update your profile. Please try again.',
          ),
        ),
      );
    } catch (error) {
      debugPrint('PROFILE ERROR: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Something went wrong. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _savingProfile = false;
        });
      }
    }
  }

  // LAB 5: ask permission and schedule/cancel notifications.
  Future<void> _toggleReminder(bool enabled) async {
    if (_busy) return;

    setState(() {
      _updatingReminder = true;
    });

    try {
      final user = ref.read(authServiceProvider).currentUser;

      if (user == null) {
        throw StateError('No authenticated user.');
      }

      // Keep the local reminder profile aligned with Firebase.
      ref.read(accountProfileProvider.notifier).updateProfile(
        user.displayName ?? '',
        user.email ?? '',
      );

      final allowed = await ref
          .read(reminderSettingsProvider.notifier)
          .setReminder(
            enabled,
            title: 'HouseDuties',
            body: 'Check your cleaning tasks and weekly schedule.',
            confirmation: 'Daily reminder enabled for 8:00 AM.',
          );

      if (!mounted) return;

      if (!allowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Notification permission was not granted.',
            ),
          ),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('REMINDER ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not update reminders. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _updatingReminder = false;
        });
      }
    }
  }

  Future<void> _toggleWeatherAlerts(bool enabled) async {
    if (_busy) return;

    setState(() {
      _updatingReminder = true;
    });

    try {
      final allowed = await ref
          .read(reminderSettingsProvider.notifier)
          .setWeatherAlerts(enabled);

      if (!mounted) return;

      if (!allowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Notification permission was not granted.',
            ),
          ),
        );
      }
    } catch (error) {
      debugPrint('WEATHER ALERT ERROR: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not update weather alerts.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _updatingReminder = false;
        });
      }
    }
  }

  // Ask for confirmation before signing out.
  Future<void> _logout() async {
    if (_busy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Log out'),
          content: const Text(
            'Are you sure you want to log out of HouseDuties?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text('Log out'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true || _busy) return;

    setState(() {
      _loggingOut = true;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final reminders = ref.read(reminderServiceProvider);

      // Cancel notifications belonging to the current session.
      // Keep the user's saved reminder preference unchanged.
      await ref
          .read(reminderSettingsProvider.notifier)
          .stopWeatherAlertsForSession();

      await reminders.cancel();
      await reminders.updateWeeklyReminders({});

      if (!mounted) return;

      // AuthGate automatically returns to the login screen.
      await authService.logout();
    } catch (error, stackTrace) {
      if (mounted) {
        ref.read(reminderSettingsProvider.notifier)
            .resumeWeatherAlertsForSession();
      }

      debugPrint('LOGOUT ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not log out. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loggingOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final reminder = ref.watch(reminderSettingsProvider);

    final user = authState.asData?.value ??
        ref.read(authServiceProvider).currentUser;

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final name = user?.displayName?.trim() ?? '';
    final email = user?.email ?? '';

    final initials = name.isEmpty
        ? ''
        : name
            .split(RegExp(r'\s+'))
            .take(2)
            .map((part) => part[0].toUpperCase())
            .join();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        Text(
          'My Account',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Your personal space in HouseDuties',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 28),

        // ACCOUNT SUMMARY
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                child: name.isEmpty
                    ? const Icon(Icons.person_outline, size: 32)
                    : Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Welcome!' : name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      email,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 30),

        // PERSONAL DETAILS
        Text(
          'Personal details',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Update your personal information.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 16),

        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    key: ValueKey('name-$name'),
                    initialValue: name,
                    enabled: !_busy,
                    textCapitalization:
                        TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null ||
                          value.trim().isEmpty) {
                        return 'Enter your name';
                      }

                      return null;
                    },
                    onSaved: (value) {
                      _name = value!.trim();
                    },
                  ),

                  const SizedBox(height: 18),

                  TextFormField(
                    key: ValueKey('email-$email'),
                    initialValue: email,
                    readOnly: true,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.mail_outline),
                      suffixIcon: Icon(Icons.lock_outline),
                      border: OutlineInputBorder(),
                      helperText: 'Your account email address',
                    ),
                  ),

                  const SizedBox(height: 24),

                  FilledButton.icon(
                    onPressed: _busy ? null : _saveProfile,
                    icon: _savingProfile
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(
                      _savingProfile
                          ? 'Saving...'
                          : 'Save changes',
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 20),

        // NOTIFICATIONS - LAB 5
        Text(
          'Notifications',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),

        Card(
          child: SwitchListTile.adaptive(
            secondary: const Icon(
              Icons.notifications_outlined,
            ),
            title: const Text('Daily reminders'),
            subtitle: const Text(
              'Every day at 8:00 AM',
            ),
            value: reminder.reminder,
            onChanged: _busy
                ? null
                : _toggleReminder,
          ),
        ),

        const SizedBox(height: 28),

        Card(
          child: SwitchListTile.adaptive(
            secondary: const Icon(Icons.cloud_outlined),
            title: const Text('Weather alerts'),
            subtitle: const Text(
              'Rain warnings for your home locations',
            ),
            value: reminder.weatherAlerts,
            onChanged: _busy
                ? null
                : _toggleWeatherAlerts,
          ),
        ),

        const SizedBox(height: 28),

        // ACCOUNT SESSION
        Text(
          'Account',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),

        OutlinedButton.icon(
          onPressed: _busy ? null : _logout,
          icon: _loggingOut
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
              : const Icon(Icons.logout),
          label: Text(
            _loggingOut
                ? 'Logging out...'
                : 'Log out',
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: colors.error,
            side: BorderSide(color: colors.error),
            padding: const EdgeInsets.symmetric(
              vertical: 16,
            ),
          ),
        ),

        const SizedBox(height: 20),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Your account is managed through Firebase '
                'Authentication. Your local data and preferences '
                'are stored separately for each account.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}