
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../providers/auth_providers.dart';
import '../../app/app_theme.dart';
import '../../providers.dart';
import 'widgets/avatar_option_chip.dart';
part 'account_page_logic.dart';

class AccountPage extends ConsumerStatefulWidget {
  const AccountPage({super.key});

  @override
  ConsumerState<AccountPage> createState() =>
      _AccountPageState();
}

class _AccountPageState extends ConsumerState<AccountPage>
    with _AccountPageLogic {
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
