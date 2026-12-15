
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../providers/auth_providers.dart';
import '../../app/app_theme.dart';
import '../../providers.dart';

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

  static const Map<String, Color> _avatarColors = {
    'sage': AppTheme.sageAccent,
    'terracotta': Color(0xFFC27A63),
    'ochre': Color(0xFFC99B4E),
    'slate': Color(0xFF6B859E),
    'plum': Color(0xFF8C6D8A),
  };

  static const Map<String, IconData> _avatarIcons = {
    'leaf': Icons.eco_outlined,
    'coffee': Icons.coffee_outlined,
    'home': Icons.home_outlined,
    'sparkles': Icons.auto_awesome_outlined,
    'pet': Icons.pets_outlined,
    'star': Icons.star_outline,
    'sun': Icons.wb_sunny_outlined,
  };

  ({Color color, IconData? icon, String colorKey, String iconKey})
      _parseAvatar(String? photoUrl) {
    if (photoUrl != null && photoUrl.startsWith('avatar:')) {
      final parts = photoUrl.split(':');
      if (parts.length == 3) {
        final cKey = _avatarColors.containsKey(parts[1]) ? parts[1] : 'sage';
        final iKey = parts[2];
        return (
          color: _avatarColors[cKey]!,
          icon: _avatarIcons[iKey],
          colorKey: cKey,
          iconKey: iKey,
        );
      }
    }
    return (
      color: AppTheme.sageAccent,
      icon: null,
      colorKey: 'sage',
      iconKey: 'initials',
    );
  }

  Future<void> _showAvatarPickerDialog(User user, String initials) async {
    if (_busy) return;

    final current = _parseAvatar(user.photoURL);
    String selectedColor = current.colorKey;
    String selectedIcon = current.iconKey;
    bool saving = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: !saving,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final previewColor = _avatarColors[selectedColor]!;
            final previewIcon = _avatarIcons[selectedIcon];

            Future<void> saveAvatar() async {
              if (saving) return;
              setDialogState(() => saving = true);

              try {
                final code = 'avatar:$selectedColor:$selectedIcon';
                await ref.read(authServiceProvider).updateAvatar(code);

                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();

                if (!mounted) return;
                setState(() {});
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('Avatar updated.')),
                );
              } catch (_) {
                setDialogState(() => saving = false);
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text('Could not update avatar. Please try again.'),
                  ),
                );
              }
            }

            return AlertDialog(
              backgroundColor: AppTheme.cardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Choose avatar',
                style: TextStyle(color: AppTheme.inkDark),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: previewColor,
                    foregroundColor: Colors.white,
                    child: previewIcon != null
                        ? Icon(previewIcon, size: 34)
                        : Text(
                            initials.isEmpty ? '?' : initials,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(height: 18),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Color',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: _avatarColors.entries.map((entry) {
                      final isSelected = selectedColor == entry.key;
                      return GestureDetector(
                        onTap: saving
                            ? null
                            : () => setDialogState(
                                () => selectedColor = entry.key,
                              ),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: entry.value,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? AppTheme.inkDark
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check,
                                  size: 18,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Style',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _AvatarOptionChip(
                        selected: selectedIcon == 'initials',
                        onTap: saving
                            ? null
                            : () => setDialogState(
                                () => selectedIcon = 'initials',
                              ),
                        child: Text(
                          initials.isEmpty ? 'AB' : initials,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.inkDark,
                          ),
                        ),
                      ),
                      ..._avatarIcons.entries.map((entry) {
                        return _AvatarOptionChip(
                          selected: selectedIcon == entry.key,
                          onTap: saving
                              ? null
                              : () => setDialogState(
                                  () => selectedIcon = entry.key,
                                ),
                          child: Icon(
                            entry.value,
                            size: 20,
                            color: AppTheme.inkDark,
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: saving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.sageAccent,
                  ),
                  onPressed: saving ? null : saveAvatar,
                  child: Text(saving ? 'Saving...' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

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

  Future<void> _showChangePasswordDialog() async {
    if (_busy) return;

    final user = ref.read(authServiceProvider).currentUser;
    if (user == null || user.email == null || user.email!.isEmpty) {
      return;
    }

    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final dialogFormKey = GlobalKey<FormState>();
    bool submitting = false;
    String? errorText;

    await showDialog<void>(
      context: context,
      barrierDismissible: !submitting,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submit() async {
              if (submitting) return;
              if (!dialogFormKey.currentState!.validate()) return;

              setDialogState(() {
                submitting = true;
                errorText = null;
              });

              try {
                final authService = ref.read(authServiceProvider);
                await authService.reauthenticate(
                  currentPasswordController.text,
                );
                await authService.updatePassword(
                  newPasswordController.text,
                );

                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();

                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text('Password updated successfully.'),
                  ),
                );
              } on FirebaseAuthException catch (e) {
                setDialogState(() {
                  submitting = false;
                  errorText = e.code == 'wrong-password' ||
                          e.code == 'invalid-credential'
                      ? 'Current password is incorrect.'
                      : 'Could not update password (${e.code}).';
                });
              } catch (_) {
                setDialogState(() {
                  submitting = false;
                  errorText = 'Something went wrong. Please try again.';
                });
              }
            }

            return AlertDialog(
              backgroundColor: AppTheme.cardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Change password',
                style: TextStyle(color: AppTheme.inkDark),
              ),
              content: Form(
                key: dialogFormKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: currentPasswordController,
                      obscureText: true,
                      enabled: !submitting,
                      textInputAction: TextInputAction.next,
                      decoration: _fieldDecoration(
                        labelText: 'Current password',
                        prefixIcon: Icons.lock_outline,
                      ),
                      validator: (v) => (v == null || v.isEmpty)
                          ? 'Enter current password'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: newPasswordController,
                      obscureText: true,
                      enabled: !submitting,
                      textInputAction: TextInputAction.next,
                      decoration: _fieldDecoration(
                        labelText: 'New password',
                        prefixIcon: Icons.password_outlined,
                      ),
                      validator: (v) {
                        if (v == null || v.length < 6) {
                          return 'At least 6 characters';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: confirmPasswordController,
                      obscureText: true,
                      enabled: !submitting,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => submit(),
                      decoration: _fieldDecoration(
                        labelText: 'Confirm new password',
                        prefixIcon: Icons.password_outlined,
                      ),
                      validator: (v) {
                        if (v != newPasswordController.text) {
                          return 'Passwords do not match';
                        }
                        return null;
                      },
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorText!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.red,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.sageAccent,
                  ),
                  onPressed: submitting ? null : submit,
                  child: Text(submitting ? 'Updating...' : 'Update'),
                ),
              ],
            );
          },
        );
      },
    );

    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
  }

  Future<void> _deleteAccount() async {
    if (_busy) return;

    final user = ref.read(authServiceProvider).currentUser;
    if (user == null) return;

    final passwordController = TextEditingController();
    bool confirmDelete = false;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Delete account',
            style: TextStyle(color: AppTheme.inkDark),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This permanently deletes your account and signs you out. '
                'This action cannot be undone.',
                style: TextStyle(color: AppTheme.inkMuted),
              ),
              if (user.email != null && user.email!.isNotEmpty) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: _fieldDecoration(
                    labelText: 'Current password',
                    prefixIcon: Icons.lock_outline,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () {
                confirmDelete = true;
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    final password = passwordController.text;
    passwordController.dispose();

    if (!mounted || proceed != true || !confirmDelete || _busy) return;

    setState(() {
      _loggingOut = true;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final reminders = ref.read(reminderServiceProvider);

      if (user.email != null && user.email!.isNotEmpty) {
        await authService.reauthenticate(password);
      }

      await ref
          .read(reminderSettingsProvider.notifier)
          .stopWeatherAlertsForSession();
      await reminders.cancel();
      await reminders.updateWeeklyReminders({});

      await authService.deleteAccount();
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final msg = error.code == 'wrong-password' ||
              error.code == 'invalid-credential'
          ? 'Incorrect password. Account was not deleted.'
          : 'Could not delete account (${error.code}).';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete account. Please try again.'),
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

  // Ask for confirmation before signing out.
  Future<void> _logout() async {
    if (_busy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppTheme.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Log out',
            style: TextStyle(color: AppTheme.inkDark),
          ),
          content: const Text(
            'Are you sure you want to log out of HouseDuties?',
            style: TextStyle(color: AppTheme.inkMuted),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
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
        ref
            .read(reminderSettingsProvider.notifier)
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

  InputDecoration _fieldDecoration({
    required String labelText,
    required IconData prefixIcon,
    IconData? suffixIcon,
    String? helperText,
  }) {
    return InputDecoration(
      labelText: labelText,
      helperText: helperText,
      helperStyle: const TextStyle(color: AppTheme.inkMuted),
      prefixIcon: Icon(prefixIcon, color: AppTheme.sageAccent),
      suffixIcon: suffixIcon == null
          ? null
          : Icon(suffixIcon, color: AppTheme.inkMuted),
      filled: true,
      fillColor: AppTheme.creamBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppTheme.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppTheme.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppTheme.sageAccent,
          width: 1.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final reminder = ref.watch(reminderSettingsProvider);

    final user = authState.asData?.value ??
        ref.read(authServiceProvider).currentUser;

    final name = user?.displayName?.trim() ?? '';
    final email = user?.email ?? '';

    final initials = name.isEmpty
        ? ''
        : name
            .split(RegExp(r'\s+'))
            .take(2)
            .map((part) => part[0].toUpperCase())
            .join();

    final avatar = _parseAvatar(user?.photoURL);

    return ColoredBox(
      color: AppTheme.creamBg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          const Text(
            'My Account',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Your personal space in HouseDuties.',
            style: TextStyle(
              fontSize: 15,
              color: AppTheme.inkMuted,
            ),
          ),
          const SizedBox(height: 18),

          // ACCOUNT SUMMARY CARD
          Card(
            color: AppTheme.cardBg,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppTheme.cardBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: user == null
                        ? null
                        : () => _showAvatarPickerDialog(user, initials),
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: avatar.color,
                          foregroundColor: Colors.white,
                          child: avatar.icon != null
                              ? Icon(avatar.icon, size: 30)
                              : name.isEmpty
                                  ? const Icon(Icons.person_outline, size: 30)
                                  : Text(
                                      initials,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppTheme.cardBg,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: const Icon(
                              Icons.edit_outlined,
                              size: 13,
                              color: AppTheme.inkDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isEmpty ? 'Welcome!' : name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          email,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // PERSONAL DETAILS
          const Text(
            'Personal details',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Update your personal information.',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.inkMuted,
            ),
          ),
          const SizedBox(height: 12),

          Card(
            color: AppTheme.cardBg,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppTheme.cardBorder),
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
                      decoration: _fieldDecoration(
                        labelText: 'Name',
                        prefixIcon: Icons.person_outline,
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

                    const SizedBox(height: 16),

                    TextFormField(
                      key: ValueKey('email-$email'),
                      initialValue: email,
                      readOnly: true,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _fieldDecoration(
                        labelText: 'Email',
                        prefixIcon: Icons.mail_outline,
                        suffixIcon: Icons.lock_outline,
                        helperText: 'Your account email address',
                      ),
                    ),

                    const SizedBox(height: 20),

                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.sageAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _busy ? null : _saveProfile,
                      icon: _savingProfile
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_outlined, size: 20),
                      label: Text(
                        _savingProfile
                            ? 'Saving...'
                            : 'Save changes',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),

          // NOTIFICATIONS - LAB 5
          const Text(
            'Notifications',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Manage daily chore reminders and rain alerts.',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.inkMuted,
            ),
          ),
          const SizedBox(height: 12),

          Card(
            color: AppTheme.cardBg,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: AppTheme.cardBorder),
            ),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 4,
                  ),
                  activeTrackColor: AppTheme.sageAccent,
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDE8DF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.notifications_outlined,
                      size: 20,
                      color: AppTheme.sageAccent,
                    ),
                  ),
                  title: const Text(
                    'Daily reminders',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.inkDark,
                    ),
                  ),
                  subtitle: const Text(
                    'Every day at 8:00 AM',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                  value: reminder.reminder,
                  onChanged: _busy
                      ? null
                      : _toggleReminder,
                ),
                const Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: AppTheme.cardBorder,
                ),
                SwitchListTile.adaptive(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 4,
                  ),
                  activeTrackColor: AppTheme.sageAccent,
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDE8DF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.cloud_outlined,
                      size: 20,
                      color: AppTheme.sageAccent,
                    ),
                  ),
                  title: const Text(
                    'Weather alerts',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.inkDark,
                    ),
                  ),
                  subtitle: const Text(
                    'Rain warnings for your home locations',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                  value: reminder.weatherAlerts,
                  onChanged: _busy
                      ? null
                      : _toggleWeatherAlerts,
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ACCOUNT & SECURITY
          const Text(
            'Account',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 12),

          OutlinedButton.icon(
            onPressed: _busy ? null : _showChangePasswordDialog,
            icon: const Icon(
              Icons.key_outlined,
              size: 20,
              color: AppTheme.sageAccent,
            ),
            label: const Text(
              'Change password',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: AppTheme.cardBg,
              foregroundColor: AppTheme.inkDark,
              side: const BorderSide(color: AppTheme.cardBorder),
              padding: const EdgeInsets.symmetric(
                vertical: 14,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),

          const SizedBox(height: 10),

          OutlinedButton.icon(
            onPressed: _busy ? null : _logout,
            icon: _loggingOut
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.red,
                    ),
                  )
                : const Icon(Icons.logout, size: 20),
            label: Text(
              _loggingOut
                  ? 'Logging out...'
                  : 'Log out',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: AppTheme.cardBg,
              foregroundColor: Colors.red,
              side: const BorderSide(color: Colors.red),
              padding: const EdgeInsets.symmetric(
                vertical: 14,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),

          const SizedBox(height: 8),

          TextButton.icon(
            onPressed: _busy ? null : _deleteAccount,
            icon: const Icon(Icons.delete_forever_outlined, size: 20),
            label: const Text(
              'Delete account permanently',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),

          const SizedBox(height: 14),

          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline,
                size: 18,
                color: AppTheme.inkMuted,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your account is managed through Firebase '
                  'Authentication. Your local data and preferences '
                  'are stored separately for each account.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AvatarOptionChip extends StatelessWidget {
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  const _AvatarOptionChip({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFDDF0E2) : AppTheme.creamBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.sageAccent : AppTheme.cardBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: child,
      ),
    );
  }
}