import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/auth_providers.dart';
import '../../providers.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  bool _updatingReminder = false;

  bool get _busy => _updatingReminder;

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
      ref
          .read(accountProfileProvider.notifier)
          .updateProfile(user.displayName ?? '', user.email ?? '');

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
            content: Text('Notification permission was not granted.'),
          ),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('REMINDER ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update reminders. Please try again.'),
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
            content: Text('Notification permission was not granted.'),
          ),
        );
      }
    } catch (error) {
      debugPrint('WEATHER ALERT ERROR: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update weather alerts.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _updatingReminder = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reminder = ref.watch(reminderSettingsProvider);

    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          // NOTIFICATIONS - LAB 5
          Text(
            'Notifications',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Manage daily chore reminders and rain alerts.',
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),

          Card(
            color: Theme.of(context).cardColor,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 4,
                  ),
                  activeTrackColor: Theme.of(context).colorScheme.primary,
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.notifications_outlined,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  title: Text(
                    'Daily reminders',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Every day at 8:00 AM',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  value: reminder.reminder,
                  onChanged: _busy ? null : _toggleReminder,
                ),
                Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: Theme.of(context).dividerColor,
                ),
                SwitchListTile.adaptive(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 4,
                  ),
                  activeTrackColor: Theme.of(context).colorScheme.primary,
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.cloud_outlined,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  title: Text(
                    'Weather alerts',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Rain warnings for your home locations',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  value: reminder.weatherAlerts,
                  onChanged: _busy ? null : _toggleWeatherAlerts,
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
