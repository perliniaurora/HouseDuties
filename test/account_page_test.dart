
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

import 'package:house_duties/providers/auth_providers.dart';
import 'package:house_duties/screens/account/account_page.dart';
import 'package:house_duties/services/auth_service.dart';
import 'package:house_duties/providers/profile_sharing_provider.dart';
import 'package:house_duties/services/profile_sharing_service.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/services/storage.dart';
import 'package:house_duties/widgets/member_avatar.dart';

import 'package:house_duties/models/reminder_settings.dart';
import 'package:house_duties/providers/reminder_settings_provider.dart';

import 'package:house_duties/services/notifications.dart';

class FakeProfileSharingService implements ProfileSharingService {
  int publishCalls = 0;
  bool failPublish = false;

  @override
  Future<void> publish() async {
    publishCalls++;

    if (failPublish) {
      throw Exception('Publish failed');
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

class FakeAccountAuthService extends AuthService {
  FakeAccountAuthService({
    required super.auth,
  });

  String? updatedName;
  String? updatedAvatar;
  String? reauthenticatedPassword;
  String? updatedPassword;

  bool failReauthentication = false;
  bool failPasswordUpdate = false;

  bool failNameUpdate = false;
  bool failNameUpdateWithGenericError = false;

  bool failPasswordUpdateWithGenericError = false;

  bool deleteAccountCalled = false;
bool failDeleteAccount = false;

bool logoutCalled = false;
bool failLogout = false;

@override
Future<void> logout() async {
  logoutCalled = true;

  if (failLogout) {
    throw Exception('Logout failed');
  }
}

@override
Future<void> updateName(String name) async {
  updatedName = name;

  if (failNameUpdateWithGenericError) {
    throw Exception('Unexpected error');
  }

  if (failNameUpdate) {
    throw FirebaseAuthException(code: 'network-request-failed');
  }
}

  @override
  Future<void> updateAvatar(String? avatarCode) async {
    updatedAvatar = avatarCode;
  }

  @override
  Future<void> reauthenticate(String currentPassword) async {
    reauthenticatedPassword = currentPassword;

    if (failReauthentication) {
      throw FirebaseAuthException(code: 'wrong-password');
    }
  }

 @override
Future<void> updatePassword(String newPassword) async {
  updatedPassword = newPassword;

  if (failPasswordUpdateWithGenericError) {
    throw Exception('Unexpected error');
  }

  if (failPasswordUpdate) {
    throw FirebaseAuthException(code: 'weak-password');
  }
}

@override
Future<void> deleteAccount() async {
  deleteAccountCalled = true;

  if (failDeleteAccount) {
    throw FirebaseAuthException(code: 'network-request-failed');
  }
}

}


class FakeAccountStorage implements AppStorage {
  final Map<String, dynamic> _values = {};

  @override
  dynamic read(String key) => _values[key];

  @override
  Future<void> write(String key, Object value) async {
    _values[key] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

class FakeReminderSettingsNotifier extends ReminderSettingsNotifier {
  bool refreshCalled = false;

  @override
  ReminderSettings build() {
    return const ReminderSettings(reminder: true);
  }

  @override
  Future<void> refreshCleaningReminders() async {
    refreshCalled = true;
    throw Exception('Reminder refresh failed');
  }
}

class FakeReminderService extends ReminderService {
  int cancelCalls = 0;
  int updateCleaningRemindersCalls = 0;

  int cancelGeneralRainAlertsCalls = 0;

  @override
Future<void> cancelGeneralRainAlerts() async {
  cancelGeneralRainAlertsCalls++;
}

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  @override
  Future<void> updateCleaningReminders(
    Map<String, String> messages,
  ) async {
    updateCleaningRemindersCalls++;
  }
}

void main() {
  testWidgets(
    'shows account details for an authenticated user',
    (tester) async {
      final user = MockUser(
        uid: 'user-1',
        email: 'alessia@example.com',
        displayName: 'Alessia',
      );

      final firebaseAuth = MockFirebaseAuth(
        mockUser: user,
        signedIn: true,
      );

      final authService = AuthService(auth: firebaseAuth);
      final sharingService = FakeProfileSharingService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authServiceProvider.overrideWithValue(authService),
            authStateProvider.overrideWith((ref) => Stream.value(user)),
            profileSharingProvider.overrideWithValue(sharingService),
            storageProvider.overrideWithValue(FakeAccountStorage()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: AccountPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('My Account'), findsOneWidget);
      expect(find.text('Alessia'), findsNWidgets(2));
      expect(find.text('alessia@example.com'), findsNWidgets(2));
      expect(find.text('Save changes'), findsOneWidget);
    },
  );

  testWidgets(
    'saves updated account name and publishes profile',
    (tester) async {
      final user = MockUser(
        uid: 'user-1',
        email: 'alessia@example.com',
        displayName: 'Alessia',
      );

      final firebaseAuth = MockFirebaseAuth(
        mockUser: user,
        signedIn: true,
      );

      final authService = FakeAccountAuthService(auth: firebaseAuth);
      final sharingService = FakeProfileSharingService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authServiceProvider.overrideWithValue(authService),
            authStateProvider.overrideWith((ref) => Stream.value(user)),
            profileSharingProvider.overrideWithValue(sharingService),
            storageProvider.overrideWithValue(FakeAccountStorage()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: AccountPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Alessia'),
        'Nuovo nome',
      );

      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(authService.updatedName, 'Nuovo nome');
      expect(sharingService.publishCalls, 1);
      expect(
        find.text('Profile updated successfully.'),
        findsOneWidget,
      );
    },
  );

    testWidgets(
    'shows warning when reminder refresh fails after saving profile',
    (tester) async {
      final user = MockUser(
        uid: 'user-1',
        email: 'alessia@example.com',
        displayName: 'Alessia',
      );

      final firebaseAuth = MockFirebaseAuth(
        mockUser: user,
        signedIn: true,
      );

      final authService = FakeAccountAuthService(auth: firebaseAuth);
      final sharingService = FakeProfileSharingService();
      final reminderNotifier = FakeReminderSettingsNotifier();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authServiceProvider.overrideWithValue(authService),
            authStateProvider.overrideWith((ref) => Stream.value(user)),
            profileSharingProvider.overrideWithValue(sharingService),
            storageProvider.overrideWithValue(FakeAccountStorage()),
            reminderSettingsProvider.overrideWith(
              () => reminderNotifier,
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: AccountPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Alessia'),
        'Nuovo nome',
      );

      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(authService.updatedName, 'Nuovo nome');
      expect(sharingService.publishCalls, 1);
      expect(reminderNotifier.refreshCalled, isTrue);
      expect(
        find.text('Profile saved, but reminders could not be updated.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'updates avatar and publishes profile',
    (tester) async {
      final user = MockUser(
        uid: 'user-1',
        email: 'alessia@example.com',
        displayName: 'Alessia',
      );

      final firebaseAuth = MockFirebaseAuth(
        mockUser: user,
        signedIn: true,
      );

      final authService = FakeAccountAuthService(auth: firebaseAuth);
      final sharingService = FakeProfileSharingService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authServiceProvider.overrideWithValue(authService),
            authStateProvider.overrideWith((ref) => Stream.value(user)),
            profileSharingProvider.overrideWithValue(sharingService),
            storageProvider.overrideWithValue(FakeAccountStorage()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: AccountPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.byType(MemberAvatar).first);
      await tester.pumpAndSettle();

      expect(find.text('Choose avatar'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(authService.updatedAvatar, isNotNull);
      expect(authService.updatedAvatar, startsWith('avatar:'));
      expect(sharingService.publishCalls, 1);
      expect(find.text('Avatar updated.'), findsOneWidget);
    },
  );

  testWidgets(
  'updates avatar with selected color and icon',
  (tester) async {
    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth);
    final sharingService = FakeProfileSharingService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          profileSharingProvider.overrideWithValue(sharingService),
          storageProvider.overrideWithValue(FakeAccountStorage()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.byType(MemberAvatar).first);
    await tester.pumpAndSettle();

    expect(find.text('Choose avatar'), findsOneWidget);

    final terracottaSwatch = find.byWidgetPredicate(
  (widget) =>
      widget is GestureDetector &&
      widget.child is Container &&
      (widget.child as Container).decoration is BoxDecoration &&
      ((widget.child as Container).decoration as BoxDecoration).color ==
          MemberAvatar.colors['terracotta'],
);

expect(terracottaSwatch, findsOneWidget);
await tester.tap(terracottaSwatch);
await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.coffee_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(authService.updatedAvatar, 'avatar:terracotta:coffee');
    expect(sharingService.publishCalls, 1);
    expect(find.text('Avatar updated.'), findsOneWidget);
  },
);

  testWidgets(
    'changes password successfully',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;

      final user = MockUser(
        uid: 'user-1',
        email: 'alessia@example.com',
        displayName: 'Alessia',
      );

      final firebaseAuth = MockFirebaseAuth(
        mockUser: user,
        signedIn: true,
      );

      final authService = FakeAccountAuthService(auth: firebaseAuth);
      final sharingService = FakeProfileSharingService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authServiceProvider.overrideWithValue(authService),
            authStateProvider.overrideWith((ref) => Stream.value(user)),
            profileSharingProvider.overrideWithValue(sharingService),
            storageProvider.overrideWithValue(FakeAccountStorage()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: AccountPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Change password'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();

      expect(find.text('Current password'), findsOneWidget);
      expect(find.text('New password'), findsOneWidget);
      expect(find.text('Confirm new password'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Current password'),
        'oldPass123',
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'New password'),
        'newPass123',
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm new password'),
        'newPass123',
      );

      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();

      expect(authService.reauthenticatedPassword, 'oldPass123');
      expect(authService.updatedPassword, 'newPass123');
      expect(
        find.text('Password updated successfully.'),
        findsOneWidget,
      );
    },
  );


    testWidgets(
    'shows error when current password is incorrect',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;

      final user = MockUser(
        uid: 'user-1',
        email: 'alessia@example.com',
        displayName: 'Alessia',
      );

      final firebaseAuth = MockFirebaseAuth(
        mockUser: user,
        signedIn: true,
      );

      final authService = FakeAccountAuthService(auth: firebaseAuth)
        ..failReauthentication = true;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authServiceProvider.overrideWithValue(authService),
            authStateProvider.overrideWith((ref) => Stream.value(user)),
            profileSharingProvider.overrideWithValue(
              FakeProfileSharingService(),
            ),
            storageProvider.overrideWithValue(FakeAccountStorage()),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: AccountPage(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

final listViews = find.byType(ListView);
print('LISTVIEWS: ${listViews.evaluate().length}');

for (final element in listViews.evaluate()) {
  print('LISTVIEW: ${element.widget}');
}

      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Current password'),
        'wrongPass123',
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'New password'),
        'newPass123',
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm new password'),
        'newPass123',
      );

      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();

      expect(authService.reauthenticatedPassword, 'wrongPass123');
      expect(authService.updatedPassword, isNull);
      expect(find.text('Current password is incorrect.'), findsOneWidget);
      expect(
  find.text('Change password'),
  findsNWidgets(2),
);
    },
  );

testWidgets(
  'shows Firebase error when password update fails',
  (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth)
      ..failPasswordUpdate = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          storageProvider.overrideWithValue(FakeAccountStorage()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Current password'),
      'current123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'New password'),
      'newPass123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm new password'),
      'newPass123',
    );

    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(authService.reauthenticatedPassword, 'current123');
    expect(authService.updatedPassword, 'newPass123');
    expect(
      find.text('Could not update password (weak-password).'),
      findsOneWidget,
    );
    expect(
  find.text('Change password'),
  findsNWidgets(2),
);
  },
);

testWidgets(
  'shows generic error when password update fails unexpectedly',
  (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth)
      ..failPasswordUpdateWithGenericError = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          storageProvider.overrideWithValue(FakeAccountStorage()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Current password'),
      'current123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'New password'),
      'newPass123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm new password'),
      'newPass123',
    );

    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(authService.reauthenticatedPassword, 'current123');
    expect(authService.updatedPassword, 'newPass123');
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Change password'), findsNWidgets(2));
  },
);

testWidgets(
  'validates new password before submitting',
  (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          storageProvider.overrideWithValue(FakeAccountStorage()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Current password'),
      'current123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'New password'),
      '123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm new password'),
      '123',
    );

    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(find.text('At least 6 characters'), findsOneWidget);
    expect(authService.reauthenticatedPassword, isNull);
    expect(authService.updatedPassword, isNull);
  },
);

testWidgets(
  'rejects password confirmation mismatch',
  (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          storageProvider.overrideWithValue(FakeAccountStorage()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Current password'),
      'current123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'New password'),
      'newPass123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm new password'),
      'different123',
    );

    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(authService.reauthenticatedPassword, isNull);
    expect(authService.updatedPassword, isNull);
  },
);

testWidgets(
  'saves profile even when group synchronization fails',
  (tester) async {
    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth);
    final sharingService = FakeProfileSharingService()
      ..failPublish = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          profileSharingProvider.overrideWithValue(sharingService),
          storageProvider.overrideWithValue(FakeAccountStorage()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).first,
      'Alessia Updated',
    );

    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(authService.updatedName, 'Alessia Updated');
    expect(sharingService.publishCalls, 1);
    expect(
      find.text(
        'Profile saved in Account, but group sync failed. Save again to retry.',
      ),
      findsOneWidget,
    );
  },
);


testWidgets(
  'shows error when saving profile fails with Firebase exception',
  (tester) async {
    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth)
      ..failNameUpdate = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          storageProvider.overrideWithValue(FakeAccountStorage()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).first,
      'Alessia Updated',
    );

    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(authService.updatedName, 'Alessia Updated');
    expect(
      find.text('Could not update your profile. Please try again.'),
      findsOneWidget,
    );
  },
);

testWidgets(
  'shows generic error when saving profile fails unexpectedly',
  (tester) async {
    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth)
      ..failNameUpdateWithGenericError = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          storageProvider.overrideWithValue(FakeAccountStorage()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).first,
      'Alessia Updated',
    );

    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(authService.updatedName, 'Alessia Updated');
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
  },
);

testWidgets(
  'cancels account deletion',
  (tester) async {
    final user = MockUser(
      isAnonymous: false,
      uid: 'account-test',
      email: 'test@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          storageProvider.overrideWithValue(FakeAccountStorage()),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Delete account permanently'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.text('Delete account permanently'));
    await tester.pumpAndSettle();

    expect(find.text('Delete account'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(authService.deleteAccountCalled, isFalse);
  },
);

testWidgets(
  'deletes account after confirmation',
  (tester) async {
    final user = MockUser(
      isAnonymous: false,
      uid: 'account-test',
      email: 'test@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth);
    final reminderService = FakeReminderService();
    final reminderNotifier = FakeReminderSettingsNotifier();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          storageProvider.overrideWithValue(FakeAccountStorage()),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          reminderSettingsProvider.overrideWith(
            () => reminderNotifier,
          ),
          reminderServiceProvider.overrideWithValue(reminderService),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

await tester.scrollUntilVisible(
  find.text('Delete account permanently'),
  200,
  scrollable: find.byType(Scrollable).first,
);

await tester.tap(find.text('Delete account permanently'));
await tester.pumpAndSettle();

expect(find.text('Delete account'), findsOneWidget);

await tester.enterText(
  find.byType(TextField).last,
  'current123',
);

await tester.tap(find.text('Delete').last);
await tester.pump();
await tester.pump(const Duration(milliseconds: 100));

    expect(authService.reauthenticatedPassword, 'current123');
    expect(reminderNotifier.state.reminder, isTrue);
    expect(reminderService.cancelGeneralRainAlertsCalls, 1);
    expect(reminderService.cancelCalls, 1);
    expect(reminderService.updateCleaningRemindersCalls, 1);
    expect(authService.deleteAccountCalled, isTrue);
  },
);

testWidgets(
  'shows error when account deletion reauthentication fails',
  (tester) async {
    final user = MockUser(
      isAnonymous: false,
      uid: 'account-test',
      email: 'test@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(auth: firebaseAuth)
      ..failReauthentication = true;

    final reminderService = FakeReminderService();
    final reminderNotifier = FakeReminderSettingsNotifier();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith((ref) => Stream.value(user)),
          storageProvider.overrideWithValue(FakeAccountStorage()),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          reminderSettingsProvider.overrideWith(
            () => reminderNotifier,
          ),
          reminderServiceProvider.overrideWithValue(reminderService),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Delete account permanently'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.text('Delete account permanently'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).last,
      'wrongPassword',
    );

    await tester.tap(find.text('Delete').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(authService.reauthenticatedPassword, 'wrongPassword');
    expect(authService.deleteAccountCalled, isFalse);
    expect(
      find.text('Incorrect password. Account was not deleted.'),
      findsOneWidget,
    );
  },
);

testWidgets('shows error when account deletion fails', (WidgetTester tester) async {
  final user = MockUser(
    isAnonymous: false,
    uid: 'account-test',
    email: 'test@example.com',
    displayName: 'Alessia',
  );

  final firebaseAuth = MockFirebaseAuth(
    mockUser: user,
    signedIn: true,
  );

  final authService = FakeAccountAuthService(auth: firebaseAuth)
    ..failDeleteAccount = true;

  final reminderService = FakeReminderService();
  final reminderNotifier = FakeReminderSettingsNotifier();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(authService),
        authStateProvider.overrideWith((ref) => Stream.value(user)),
        storageProvider.overrideWithValue(FakeAccountStorage()),
        profileSharingProvider.overrideWithValue(FakeProfileSharingService()),
        reminderSettingsProvider.overrideWith(() => reminderNotifier),
        reminderServiceProvider.overrideWithValue(reminderService),
      ],
      child: const MaterialApp(
  home: Scaffold(
    body: AccountPage(),
  ),
),
    ),
  );

  await tester.pumpAndSettle();

  await tester.scrollUntilVisible(
    find.text('Delete account permanently'),
    200,
    scrollable: find.byType(Scrollable).first,
  );

  await tester.tap(find.text('Delete account permanently'));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byType(TextField).last,
    'current123',
  );

  await tester.tap(find.text('Delete').last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  expect(authService.reauthenticatedPassword, 'current123');
  expect(authService.deleteAccountCalled, isTrue);

  expect(
    find.text('Could not delete account (network-request-failed).'),
    findsOneWidget,
  );
});

testWidgets(
  'cancels logout when confirmation is dismissed',
  (WidgetTester tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;

    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(
      auth: firebaseAuth,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith(
            (ref) => Stream.value(user),
          ),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          storageProvider.overrideWithValue(
            FakeAccountStorage(),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('My Account'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(find.text('Are you sure you want to log out of HouseDuties?'),
        findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Are you sure you want to log out of HouseDuties?'),
        findsNothing);

    expect(authService.logoutCalled, isFalse);
  },
);

testWidgets(
  'shows error when logout fails',
  (WidgetTester tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;

    final user = MockUser(
      uid: 'user-1',
      email: 'alessia@example.com',
      displayName: 'Alessia',
    );

    final firebaseAuth = MockFirebaseAuth(
      mockUser: user,
      signedIn: true,
    );

    final authService = FakeAccountAuthService(
      auth: firebaseAuth,
    )..failLogout = true;

    final reminderService = FakeReminderService();
    final reminderNotifier = FakeReminderSettingsNotifier();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(authService),
          authStateProvider.overrideWith(
            (ref) => Stream.value(user),
          ),
          profileSharingProvider.overrideWithValue(
            FakeProfileSharingService(),
          ),
          storageProvider.overrideWithValue(
            FakeAccountStorage(),
          ),
          reminderSettingsProvider.overrideWith(
            () => reminderNotifier,
          ),
          reminderServiceProvider.overrideWithValue(
            reminderService,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: AccountPage(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(
      find.text('Are you sure you want to log out of HouseDuties?'),
      findsOneWidget,
    );

    await tester.tap(
      find.widgetWithText(FilledButton, 'Log out'),
    );

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(authService.logoutCalled, isTrue);

    expect(
      find.text('Could not log out. Please try again.'),
      findsOneWidget,
    );
  },
);

}
