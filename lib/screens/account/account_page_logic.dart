




part of 'account_page.dart';

mixin _AccountPageLogic on ConsumerState<AccountPage> {
  final _formKey = GlobalKey<FormState>();

  String _name = '';

  bool _savingProfile = false;
  bool _loggingOut = false;

  bool get _busy => _savingProfile || _loggingOut;

  static const Map<String, Color> _avatarColors = {
    'sage': AppColors.primary,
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

  ({Color color, IconData? icon, String colorKey, String iconKey}) _parseAvatar(
    String? photoUrl,
  ) {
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
      color: AppColors.primary,
      icon: null,
      colorKey: 'sage',
      iconKey: 'initials',
    );
  }

  Future<void> _showAvatarPickerDialog(User user, String initials) async {
    if (_busy) return;

    final messenger = ScaffoldMessenger.of(context);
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
                Navigator.of(dialogContext, rootNavigator: true).pop();

                if (!mounted) return;
                setState(() {});
                messenger.showSnackBar(
                  const SnackBar(content: Text('Avatar updated.')),
                );
              } catch (_) {
                if (dialogContext.mounted) {
                  setDialogState(() => saving = false);
                }
                if (!mounted) return;
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Could not update avatar. Please try again.'),
                  ),
                );
              }
            }

            return AlertDialog(
              backgroundColor: Theme.of(context).cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Choose avatar',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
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
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Color',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                                  ? Theme.of(context).colorScheme.onSurface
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
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Style',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      AvatarOptionChip(
                        selected: selectedIcon == 'initials',
                        onTap: saving
                            ? null
                            : () => setDialogState(
                                () => selectedIcon = 'initials',
                              ),
                        child: Text(
                          initials.isEmpty ? 'AB' : initials,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                      ..._avatarIcons.entries.map((entry) {
                        return AvatarOptionChip(
                          selected: selectedIcon == entry.key,
                          onTap: saving
                              ? null
                              : () => setDialogState(
                                  () => selectedIcon = entry.key,
                                ),
                          child: Icon(
                            entry.value,
                            size: 20,
                            color: Theme.of(context).colorScheme.onSurface,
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
                      : () => Navigator.of(
                          dialogContext,
                          rootNavigator: true,
                        ).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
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

  Future<void> _saveProfile() async {
    if (_busy) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    _formKey.currentState!.save();
    final messenger = ScaffoldMessenger.of(context);

    setState(() {
      _savingProfile = true;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final user = authService.currentUser;

      if (user == null) {
        throw StateError('No authenticated user.');
      }

      await authService.updateName(_name);

      if (!mounted) return;

      ref
          .read(accountProfileProvider.notifier)
          .updateProfile(_name, user.email ?? '');

      try {
        if (ref.read(reminderSettingsProvider).reminder) {
          await ref
              .read(reminderSettingsProvider.notifier)
              .refreshCleaningReminders();
        }
      } catch (_) {
        if (!mounted) return;
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Profile saved, but reminders could not be updated.'),
          ),
        );
        return;
      }

      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Profile updated successfully.')),
      );
    } on FirebaseAuthException catch (error) {
      debugPrint('PROFILE ERROR: ${error.code}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not update your profile. Please try again.'),
        ),
      );
    } catch (error) {
      debugPrint('PROFILE ERROR: $error');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Something went wrong. Please try again.'),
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

  Future<void> _showChangePasswordDialog() async {
    if (_busy) return;

    final user = ref.read(authServiceProvider).currentUser;
    if (user == null || user.email == null || user.email!.isEmpty) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final dialogFormKey = GlobalKey<FormState>();
    bool submitting = false;
    String? errorText;

    try {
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
                  await authService.updatePassword(newPasswordController.text);

                  if (!dialogContext.mounted) return;
                  Navigator.of(dialogContext, rootNavigator: true).pop();

                  if (!mounted) return;
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Password updated successfully.'),
                    ),
                  );
                } on FirebaseAuthException catch (e) {
                  if (!dialogContext.mounted) return;
                  setDialogState(() {
                    submitting = false;
                    errorText =
                        e.code == 'wrong-password' ||
                            e.code == 'invalid-credential'
                        ? 'Current password is incorrect.'
                        : 'Could not update password (${e.code}).';
                  });
                } catch (_) {
                  if (!dialogContext.mounted) return;
                  setDialogState(() {
                    submitting = false;
                    errorText = 'Something went wrong. Please try again.';
                  });
                }
              }

              return AlertDialog(
                backgroundColor: Theme.of(context).cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Text(
                  'Change password',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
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
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.error,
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
                        : () => Navigator.of(
                            dialogContext,
                            rootNavigator: true,
                          ).pop(),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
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
    } finally {
      currentPasswordController.dispose();
      newPasswordController.dispose();
      confirmPasswordController.dispose();
    }
  }

  Future<void> _deleteAccount() async {
    if (_busy) return;

    final authService = ref.read(authServiceProvider);
    final user = authService.currentUser;
    if (user == null) return;

    final messenger = ScaffoldMessenger.of(context);
    final passwordController = TextEditingController();
    bool confirmDelete = false;
    bool? proceed;
    var password = '';

    try {
      proceed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: Theme.of(dialogContext).cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Delete account',
              style: TextStyle(
                color: Theme.of(dialogContext).colorScheme.onSurface,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This permanently deletes your account and signs you out. '
                  'This action cannot be undone.',
                  style: TextStyle(
                    color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  ),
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
                onPressed: () =>
                    Navigator.of(dialogContext, rootNavigator: true).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialogContext).colorScheme.error,
                  foregroundColor: Theme.of(dialogContext).colorScheme.onError,
                ),
                onPressed: () {
                  confirmDelete = true;
                  Navigator.of(dialogContext, rootNavigator: true).pop(true);
                },
                child: const Text('Delete'),
              ),
            ],
          );
        },
      );
      password = passwordController.text;
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        passwordController.dispose();
      });
    }

    if (!mounted || proceed != true || !confirmDelete || _busy) return;

    setState(() {
      _loggingOut = true;
    });

    bool deleted = false;

    try {
      final reminders = ref.read(reminderServiceProvider);

      if (user.email != null && user.email!.isNotEmpty) {
        await authService.reauthenticate(password);
      }

      await ref
          .read(reminderSettingsProvider.notifier)
          .stopWeatherAlertsForSession();
      await reminders.cancel();
      await reminders.updateCleaningReminders({});

      // Rilascia il focus prima di eliminare l'account senza forzare
      // notifiche su elementi già in smontaggio.
      FocusScope.of(context).unfocus();
      await authService.deleteAccount();
      deleted = true;
    } on FirebaseAuthException catch (error) {
      if (!mounted || deleted) return;
      final msg =
          error.code == 'wrong-password' || error.code == 'invalid-credential'
          ? 'Incorrect password. Account was not deleted.'
          : 'Could not delete account (${error.code}).';
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } catch (_) {
      if (!mounted || deleted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not delete account. Please try again.'),
        ),
      );
    } finally {
      if (mounted && !deleted) {
        setState(() {
          _loggingOut = false;
        });
      }
    }
  }

  Future<void> _logout() async {
    if (_busy) return;

    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Theme.of(dialogContext).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Log out',
            style: TextStyle(
              color: Theme.of(dialogContext).colorScheme.onSurface,
            ),
          ),
          content: Text(
            'Are you sure you want to log out of HouseDuties?',
            style: TextStyle(
              color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext, rootNavigator: true).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              onPressed: () {
                Navigator.of(dialogContext, rootNavigator: true).pop(true);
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

    bool loggedOut = false;

    try {
      final authService = ref.read(authServiceProvider);
      final reminders = ref.read(reminderServiceProvider);

      await ref
          .read(reminderSettingsProvider.notifier)
          .stopWeatherAlertsForSession();

      await reminders.cancel();
      await reminders.updateCleaningReminders({});

      if (!mounted) return;

      await authService.logout();
      loggedOut = true;
    } catch (error, stackTrace) {
      if (mounted) {
        ref
            .read(reminderSettingsProvider.notifier)
            .resumeWeatherAlertsForSession();
      }

      debugPrint('LOGOUT ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted || loggedOut) return;

      messenger.showSnackBar(
        const SnackBar(content: Text('Could not log out. Please try again.')),
      );
    } finally {
      if (mounted && !loggedOut) {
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
      helperStyle: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      prefixIcon: Icon(
        prefixIcon,
        color: Theme.of(context).colorScheme.primary,
      ),
      suffixIcon: suffixIcon == null
          ? null
          : Icon(
              suffixIcon,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      filled: true,
      fillColor: Theme.of(context).scaffoldBackgroundColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Theme.of(context).dividerColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Theme.of(context).dividerColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 1.5,
        ),
      ),
    );
  }
}