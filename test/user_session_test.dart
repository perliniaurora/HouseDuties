import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/home_group.dart';

import 'package:house_duties/services/auth_service.dart';
import 'package:house_duties/services/profile_sharing_service.dart';
import 'package:house_duties/services/sync_service.dart';

import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/providers/profile_sharing_provider.dart';
import 'package:house_duties/services/profile_sharing_service.dart';

import 'package:house_duties/auth/user_session.dart';
import 'package:house_duties/models/account_profile.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/models/reminder_settings.dart';
import 'package:house_duties/providers/account_profile_provider.dart';
import 'package:house_duties/providers/calendar_schedule_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/reminder_settings_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/services/intro_preferences.dart';
import 'package:house_duties/services/notifications.dart';
import 'package:house_duties/services/storage.dart';

class FakeReminderService extends ReminderService {
  int cancelCalls = 0;
  int cancelRainCalls = 0;
  int updateCleaningCalls = 0;
  int scheduleDailyCalls = 0;

  Completer<void>? cancelCompleter;

  Completer<void>? scheduleDailyCompleter;
  bool failFirstCancel = false;

  @override
  Future<void> cancel() async {
    cancelCalls++;

    if (failFirstCancel && cancelCalls == 1) {
      throw StateError('Notification initialization failed');
    }

    await cancelCompleter?.future;
  }

  @override
  Future<void> cancelGeneralRainAlerts() async {
    cancelRainCalls++;
  }

  @override
  Future<void> updateCleaningReminders(Map<String, String> messages) async {
    updateCleaningCalls++;
    expect(messages, isEmpty);
  }

  @override
  Future<void> scheduleDaily({
    required String title,
    required String body,
  }) async {
    scheduleDailyCalls++;
    expect(title, 'HouseDuties');
    expect(body, 'Check your cleaning tasks and schedule.');

    await scheduleDailyCompleter?.future;
  }
}

class FakeProfileSharingService implements ProfileSharingService {
  FakeProfileSharingService({this.failOnPublish = false});

  final bool failOnPublish;

  int publishCalls = 0;
  int disposeCalls = 0;

  @override
  Future<void> publish() async {
    publishCalls++;

    if (failOnPublish) {
      throw Exception('Simulated profile sharing failure');
    }
  }

  @override
  void dispose() {
    disposeCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

class FakeHomeGroupsNotifier extends HomeGroupsNotifier {
  FakeHomeGroupsNotifier({this.initialGroups = const []});

  final List<HomeGroup> initialGroups;

  @override
  HomeGroupsState build() => HomeGroupsState(
    groups: initialGroups,
    activeGroup: null,
    syncStatus: GroupSyncStatus.ready,
  );

  void updateGroups(List<HomeGroup> groups) {
    state = HomeGroupsState(
      groups: groups,
      activeGroup: null,
      syncStatus: GroupSyncStatus.ready,
    );
  }
}

class FakeCalendarScheduleNotifier extends CalendarScheduleNotifier {
  @override
  CalendarSchedulesState build() => {};
}

class FakeReminderSettingsNotifier extends ReminderSettingsNotifier {
  FakeReminderSettingsNotifier(
    this.initialSettings, {
    this.failOnRefresh = false,
    this.failOnBuild = false,
    this.onFirstRefresh,
  });

  void Function()? onFirstRefresh;
  Completer<void>? secondRefreshCompleter;

  final ReminderSettings initialSettings;
  final bool failOnRefresh;
  final bool failOnBuild;

  int refreshCalls = 0;
  bool disposed = false;

  int weatherRefreshCalls = 0;

  Completer<void>? refreshCompleter;

  @override
  ReminderSettings build() {
    ref.onDispose(() {
      disposed = true;
    });

    if (failOnBuild) {
      throw Exception('Simulated reminder settings initialization failure');
    }

    return initialSettings;
  }

  @override
  Future<void> refreshCleaningReminders() async {
    refreshCalls++;

    if (refreshCalls == 1) {
      onFirstRefresh?.call();
    }

    if (refreshCalls == 2) {
      await secondRefreshCompleter?.future;
    }

    await refreshCompleter?.future;

    if (failOnRefresh) {
      throw Exception('Simulated cleaning reminder failure');
    }
  }

  @override
  Future<void> refreshWeatherAlerts() async {
    weatherRefreshCalls++;
  }
}

Widget createTestApp({
  required FakeReminderService reminders,
  required IntroPreferences preferences,
}) {
  return MaterialApp(
    home: UserSession(
      uid: null,
      name: '',
      email: '',
      introPreferences: preferences,
      reminderService: reminders,
      home: const SizedBox(),
      appBuilder: (home) => MaterialApp(home: home),
    ),
  );
}

Widget createAuthenticatedTestApp({
  required FakeReminderService reminders,
  required IntroPreferences preferences,
  required ProviderContainer Function(
    AppStorage storage,
    String uid,
    String displayName,
    ReminderService reminders,
  )
  containerFactory,
  String name = 'Alessia',
  String email = 'alessia@example.com',
  String avatarCode = 'avatar-1',
}) {
  return MaterialApp(
    home: UserSession(
      uid: 'user-1',
      name: name,
      email: email,
      avatarCode: avatarCode,
      introPreferences: preferences,
      reminderService: reminders,
      containerFactory: containerFactory,
      home: const Scaffold(body: Text('Authenticated home')),
      appBuilder: (home) => MaterialApp(home: home),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'house_duties_user_session_',
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);

    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  void installPathProviderMock() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getApplicationDocumentsDirectory') {
            return tempDir.path;
          }

          return null;
        });
  }

  ProviderContainer createTestContainer({
    required AppStorage storage,
    required String uid,
    required String displayName,
    required FakeReminderService reminders,
    required FakeReminderSettingsNotifier settingsNotifier,
    FakeHomeGroupsNotifier? groupsNotifier,
    FakeProfileSharingService? sharingService,
  }) {
    return ProviderContainer(
      retry: (retryCount, error) => null,
      overrides: [
        storageProvider.overrideWithValue(storage),
        currentUserIdProvider.overrideWithValue(uid),
        currentUserDisplayNameProvider.overrideWithValue(displayName),
        reminderServiceProvider.overrideWithValue(reminders),
        homeGroupsProvider.overrideWith(
          () => groupsNotifier ?? FakeHomeGroupsNotifier(),
        ),
        calendarScheduleProvider.overrideWith(
          () => FakeCalendarScheduleNotifier(),
        ),
        reminderSettingsProvider.overrideWith(() => settingsNotifier),
        profileSharingProvider.overrideWithValue(
          sharingService ?? FakeProfileSharingService(),
        ),
      ],
    );
  }

  Future<void> pumpAuthenticatedSession(WidgetTester tester) async {
    await tester.pump();

    // Permette il completamento delle operazioni reali sul filesystem.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  group('UserSession - signed out', () {
    testWidgets('shows loading while notifications are being cleared', (
      tester,
    ) async {
      final reminders = FakeReminderService()
        ..cancelCompleter = Completer<void>();

      await tester.pumpWidget(
        createTestApp(
          reminders: reminders,
          preferences: IntroPreferences.inMemory(),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(reminders.cancelCalls, 1);

      reminders.cancelCompleter!.complete();

      await tester.pumpAndSettle();

      expect(find.text('HouseDuties'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
    });

    testWidgets('clears all previous session notifications', (tester) async {
      final reminders = FakeReminderService();

      await tester.pumpWidget(
        createTestApp(
          reminders: reminders,
          preferences: IntroPreferences.inMemory(),
        ),
      );

      await tester.pumpAndSettle();

      expect(reminders.cancelCalls, 1);
      expect(reminders.cancelRainCalls, 1);
      expect(reminders.updateCleaningCalls, 1);
    });

    testWidgets('shows the introduction to a first-time user', (tester) async {
      final reminders = FakeReminderService();
      final preferences = IntroPreferences.inMemory();

      await tester.pumpWidget(
        createTestApp(reminders: reminders, preferences: preferences),
      );

      await tester.pumpAndSettle();

      expect(find.text('HouseDuties'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('Cleaning tasks by room'), findsOneWidget);
      expect(find.text('Smart cleaning shifts'), findsOneWidget);
      expect(preferences.hasSeenIntro, isFalse);
    });

    testWidgets('shows an error and retries initialization', (tester) async {
      final reminders = FakeReminderService()..failFirstCancel = true;

      final preferences = IntroPreferences.inMemory();

      await tester.pumpWidget(
        createTestApp(reminders: reminders, preferences: preferences),
      );

      await tester.pumpAndSettle();

      expect(find.text('Could not initialize your session.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(reminders.cancelCalls, 1);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(reminders.cancelCalls, 2);
      expect(reminders.cancelRainCalls, 1);
      expect(reminders.updateCleaningCalls, 1);
      expect(find.text('Get started'), findsOneWidget);
    });
  });

  group('UserSession - authenticated', () {
    testWidgets(
      'initializes the authenticated session and synchronizes profile',
      (tester) async {
        installPathProviderMock();

        final reminders = FakeReminderService();
        final preferences = IntroPreferences.inMemory();
        final settingsNotifier = FakeReminderSettingsNotifier(
          const ReminderSettings(),
        );

        ProviderContainer? container;

        var factoryCalls = 0;

        await tester.pumpWidget(
          createAuthenticatedTestApp(
            reminders: reminders,
            preferences: preferences,
            containerFactory: (storage, uid, displayName, reminderService) {
              factoryCalls++;
              container = createTestContainer(
                storage: storage,
                uid: uid,
                displayName: displayName,
                reminders: reminders,
                settingsNotifier: settingsNotifier,
              );

              return container!;
            },
          ),
        );

        await pumpAuthenticatedSession(tester);

        expect(factoryCalls, 1);
        expect(container, isNotNull);

        expect(find.text('Could not initialize your session.'), findsNothing);

        expect(reminders.cancelCalls, 1);
        expect(reminders.cancelRainCalls, 1);
        expect(reminders.updateCleaningCalls, 1);

        final profile = container!.read(accountProfileProvider);

        expect(profile.name, 'Alessia');
        expect(profile.email, 'alessia@example.com');
        expect(profile.avatarCode, 'avatar-1');

        expect(settingsNotifier.refreshCalls, 0);

        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets('restores daily reminders when enabled', (tester) async {
      installPathProviderMock();

      final reminders = FakeReminderService();
      final preferences = IntroPreferences.inMemory();
      final settingsNotifier = FakeReminderSettingsNotifier(
        const ReminderSettings(reminder: true),
      );

      await tester.pumpWidget(
        createAuthenticatedTestApp(
          reminders: reminders,
          preferences: preferences,
          containerFactory: (storage, uid, displayName, reminderService) {
            return createTestContainer(
              storage: storage,
              uid: uid,
              displayName: displayName,
              reminders: reminders,
              settingsNotifier: settingsNotifier,
            );
          },
        ),
      );

      await pumpAuthenticatedSession(tester);

      expect(reminders.scheduleDailyCalls, 1);
      expect(settingsNotifier.refreshCalls, 1);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('updates the profile when user details change', (tester) async {
      installPathProviderMock();

      final reminders = FakeReminderService();
      final preferences = IntroPreferences.inMemory();
      final settingsNotifier = FakeReminderSettingsNotifier(
        const ReminderSettings(),
      );

      ProviderContainer? container;

      ProviderContainer factory(
        AppStorage storage,
        String uid,
        String displayName,
        ReminderService reminderService,
      ) {
        container = createTestContainer(
          storage: storage,
          uid: uid,
          displayName: displayName,
          reminders: reminders,
          settingsNotifier: settingsNotifier,
        );

        return container!;
      }

      await tester.pumpWidget(
        createAuthenticatedTestApp(
          reminders: reminders,
          preferences: preferences,
          containerFactory: factory,
        ),
      );

      await pumpAuthenticatedSession(tester);

      expect(container!.read(accountProfileProvider).name, 'Alessia');

      // Ricostruisce UserSession senza modificare i dati del profilo.
      await tester.pumpWidget(
        createAuthenticatedTestApp(
          reminders: reminders,
          preferences: preferences,
          containerFactory: factory,
          name: 'Alessia',
          email: 'alessia@example.com',
          avatarCode: 'avatar-1',
        ),
      );

      await tester.pump();

      // Il profilo deve rimanere invariato.
      expect(container!.read(accountProfileProvider).name, 'Alessia');
      expect(
        container!.read(accountProfileProvider).email,
        'alessia@example.com',
      );
      expect(container!.read(accountProfileProvider).avatarCode, 'avatar-1');

      await tester.pumpWidget(
        createAuthenticatedTestApp(
          reminders: reminders,
          preferences: preferences,
          containerFactory: factory,
          name: 'Alessia Updated',
          email: 'updated@example.com',
          avatarCode: 'avatar-2',
        ),
      );

      await tester.pump();

      final updatedProfile = container!.read(accountProfileProvider);

      expect(updatedProfile.name, 'Alessia Updated');
      expect(updatedProfile.email, 'updated@example.com');
      expect(updatedProfile.avatarCode, 'avatar-2');

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('handles profile publishing errors', (tester) async {
      installPathProviderMock();

      final reminders = FakeReminderService();
      final preferences = IntroPreferences.inMemory();
      final settingsNotifier = FakeReminderSettingsNotifier(
        const ReminderSettings(),
      );
      final groupsNotifier = FakeHomeGroupsNotifier(
        initialGroups: [
          const HomeGroup(id: 'group-1', name: 'Casa', location: 'Jesi'),
        ],
      );
      final sharingService = FakeProfileSharingService(failOnPublish: true);

      ProviderContainer? container;

      await tester.pumpWidget(
        createAuthenticatedTestApp(
          reminders: reminders,
          preferences: preferences,
          containerFactory: (storage, uid, displayName, reminderService) {
            container = createTestContainer(
              storage: storage,
              uid: uid,
              displayName: displayName,
              reminders: reminders,
              settingsNotifier: settingsNotifier,
              groupsNotifier: groupsNotifier,
              sharingService: sharingService,
            );

            return container!;
          },
        ),
      );

      await pumpAuthenticatedSession(tester);

      expect(sharingService.publishCalls, greaterThan(0));
      expect(find.text('Could not initialize your session.'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('refreshes cleaning reminders after calendar changes', (
      tester,
    ) async {
      installPathProviderMock();

      final reminders = FakeReminderService();
      final preferences = IntroPreferences.inMemory();

      final settingsNotifier = FakeReminderSettingsNotifier(
        const ReminderSettings(weatherAlerts: true),
      );

      ProviderContainer? container;

      await tester.pumpWidget(
        createAuthenticatedTestApp(
          reminders: reminders,
          preferences: preferences,
          containerFactory: (storage, uid, displayName, reminderService) {
            container = createTestContainer(
              storage: storage,
              uid: uid,
              displayName: displayName,
              reminders: reminders,
              settingsNotifier: settingsNotifier,
            );

            return container!;
          },
        ),
      );

      await pumpAuthenticatedSession(tester);

      expect(settingsNotifier.refreshCalls, 0);

      // Fa scattare il timer di 300 ms del calendario.
      await tester.pump(const Duration(milliseconds: 350));

      expect(settingsNotifier.refreshCalls, 1);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('handles cleaning reminder refresh errors', (tester) async {
      installPathProviderMock();

      final reminders = FakeReminderService();
      final preferences = IntroPreferences.inMemory();

      final settingsNotifier = FakeReminderSettingsNotifier(
        const ReminderSettings(weatherAlerts: true),
        failOnRefresh: true,
      );

      ProviderContainer? container;

      await tester.pumpWidget(
        createAuthenticatedTestApp(
          reminders: reminders,
          preferences: preferences,
          containerFactory: (storage, uid, displayName, reminderService) {
            container = createTestContainer(
              storage: storage,
              uid: uid,
              displayName: displayName,
              reminders: reminders,
              settingsNotifier: settingsNotifier,
            );

            return container!;
          },
        ),
      );

      await pumpAuthenticatedSession(tester);

      await tester.pump(const Duration(milliseconds: 350));

      expect(settingsNotifier.refreshCalls, 1);
      expect(find.text('Could not initialize your session.'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'disposes the container when unmounted during daily reminder restoration',
      (tester) async {
        installPathProviderMock();

        final reminders = FakeReminderService()
          ..scheduleDailyCompleter = Completer<void>();

        final preferences = IntroPreferences.inMemory();
        final settingsNotifier = FakeReminderSettingsNotifier(
          const ReminderSettings(reminder: true),
        );

        ProviderContainer? container;

        await tester.pumpWidget(
          createAuthenticatedTestApp(
            reminders: reminders,
            preferences: preferences,
            containerFactory: (storage, uid, displayName, reminderService) {
              container = createTestContainer(
                storage: storage,
                uid: uid,
                displayName: displayName,
                reminders: reminders,
                settingsNotifier: settingsNotifier,
              );

              return container!;
            },
          ),
        );

        await pumpAuthenticatedSession(tester);

        expect(reminders.scheduleDailyCalls, 1);
        expect(container, isNotNull);

        // Smonta UserSession mentre scheduleDaily è ancora in attesa.
        await tester.pumpWidget(const SizedBox());

        // Completa l'operazione dopo lo smontaggio.
        reminders.scheduleDailyCompleter!.complete();

        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });

        await tester.pump();

        expect(find.text('Authenticated home'), findsNothing);
      },
    );

    testWidgets('refreshes weather alerts every 15 minutes', (tester) async {
      installPathProviderMock();

      final reminders = FakeReminderService();
      final preferences = IntroPreferences.inMemory();
      final settingsNotifier = FakeReminderSettingsNotifier(
        const ReminderSettings(),
      );

      await tester.pumpWidget(
        createAuthenticatedTestApp(
          reminders: reminders,
          preferences: preferences,
          containerFactory: (storage, uid, displayName, reminderService) {
            return createTestContainer(
              storage: storage,
              uid: uid,
              displayName: displayName,
              reminders: reminders,
              settingsNotifier: settingsNotifier,
            );
          },
        ),
      );

      await pumpAuthenticatedSession(tester);

      final initialWeatherCalls = settingsNotifier.weatherRefreshCalls;

      // Avanza il tempo simulato fino al timer periodico.
      await tester.pump(const Duration(minutes: 15));

      expect(
        settingsNotifier.weatherRefreshCalls,
        greaterThan(initialWeatherCalls),
      );

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('disposes the container when session initialization fails', (
      tester,
    ) async {
      installPathProviderMock();

      final reminders = FakeReminderService();
      final preferences = IntroPreferences.inMemory();

      final settingsNotifier = FakeReminderSettingsNotifier(
        const ReminderSettings(),
        failOnBuild: true,
      );

      ProviderContainer? container;

      await tester.pumpWidget(
        createAuthenticatedTestApp(
          reminders: reminders,
          preferences: preferences,
          containerFactory: (storage, uid, displayName, reminderService) {
            container = createTestContainer(
              storage: storage,
              uid: uid,
              displayName: displayName,
              reminders: reminders,
              settingsNotifier: settingsNotifier,
            );

            return container!;
          },
        ),
      );

      await pumpAuthenticatedSession(tester);

      expect(container, isNotNull);
      expect(settingsNotifier.disposed, isTrue);
      expect(find.text('Could not initialize your session.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'disposes the container when unmounted during cleaning reminder refresh',
      (tester) async {
        installPathProviderMock();

        final reminders = FakeReminderService();
        final preferences = IntroPreferences.inMemory();

        final settingsNotifier = FakeReminderSettingsNotifier(
          const ReminderSettings(reminder: true),
        )..refreshCompleter = Completer<void>();

        ProviderContainer? container;

        await tester.pumpWidget(
          createAuthenticatedTestApp(
            reminders: reminders,
            preferences: preferences,
            containerFactory: (storage, uid, displayName, reminderService) {
              container = createTestContainer(
                storage: storage,
                uid: uid,
                displayName: displayName,
                reminders: reminders,
                settingsNotifier: settingsNotifier,
              );

              return container!;
            },
          ),
        );

        await pumpAuthenticatedSession(tester);

        expect(reminders.scheduleDailyCalls, 1);
        expect(settingsNotifier.refreshCalls, 1);
        expect(container, isNotNull);

        // Smonta UserSession mentre il refresh è ancora in attesa.
        await tester.pumpWidget(const SizedBox());

        // Completa il refresh dopo lo smontaggio.
        settingsNotifier.refreshCompleter!.complete();

        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });

        await tester.pump();

        expect(find.text('Authenticated home'), findsNothing);
      },
    );

    testWidgets(
      'disposes the container when unmounted during the second cleaning refresh',
      (tester) async {
        installPathProviderMock();

        final reminders = FakeReminderService();
        final preferences = IntroPreferences.inMemory();
        final secondRefreshCompleter = Completer<void>();

        late ProviderContainer container;

        final settingsNotifier = FakeReminderSettingsNotifier(
          const ReminderSettings(reminder: true),
        );

        settingsNotifier.secondRefreshCompleter = secondRefreshCompleter;

        settingsNotifier.onFirstRefresh = () {
          container
              .read(accountProfileProvider.notifier)
              .updateProfile('Temporary name', 'temporary@example.com');
        };

        await tester.pumpWidget(
          createAuthenticatedTestApp(
            reminders: reminders,
            preferences: preferences,
            containerFactory: (storage, uid, displayName, reminderService) {
              container = createTestContainer(
                storage: storage,
                uid: uid,
                displayName: displayName,
                reminders: reminders,
                settingsNotifier: settingsNotifier,
              );
              return container;
            },
          ),
        );

        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pump();

        expect(settingsNotifier.refreshCalls, 2);

        await tester.pumpWidget(const SizedBox());

        secondRefreshCompleter.complete();
        await tester.pump();

        expect(settingsNotifier.disposed, isTrue);
      },
    );
  });

  testWidgets('publishes the profile when groups become available', (
    tester,
  ) async {
    installPathProviderMock();

    final reminders = FakeReminderService();
    final preferences = IntroPreferences.inMemory();
    final settingsNotifier = FakeReminderSettingsNotifier(
      const ReminderSettings(),
    );
    final groupsNotifier = FakeHomeGroupsNotifier();
    final sharingService = FakeProfileSharingService();

    ProviderContainer? container;

    await tester.pumpWidget(
      createAuthenticatedTestApp(
        reminders: reminders,
        preferences: preferences,
        containerFactory: (storage, uid, displayName, reminderService) {
          container = createTestContainer(
            storage: storage,
            uid: uid,
            displayName: displayName,
            reminders: reminders,
            settingsNotifier: settingsNotifier,
            groupsNotifier: groupsNotifier,
            sharingService: sharingService,
          );

          return container!;
        },
      ),
    );

    await pumpAuthenticatedSession(tester);

    expect(sharingService.publishCalls, 0);

    container!.read(homeGroupsProvider.notifier);

    // Simula il caricamento di un gruppo.
    groupsNotifier.updateGroups([
      const HomeGroup(id: 'group-1', name: 'Casa', location: 'Jesi'),
    ]);

    await tester.pump();

    // Lascia completare la pubblicazione asincrona.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    expect(sharingService.publishCalls, greaterThan(0));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('publishes the profile when the app resumes', (tester) async {
    installPathProviderMock();

    final reminders = FakeReminderService();
    final preferences = IntroPreferences.inMemory();
    final settingsNotifier = FakeReminderSettingsNotifier(
      const ReminderSettings(),
    );
    final groupsNotifier = FakeHomeGroupsNotifier(
      initialGroups: [
        const HomeGroup(id: 'group-1', name: 'Casa', location: 'Jesi'),
      ],
    );
    final sharingService = FakeProfileSharingService();

    ProviderContainer? container;

    await tester.pumpWidget(
      createAuthenticatedTestApp(
        reminders: reminders,
        preferences: preferences,
        containerFactory: (storage, uid, displayName, reminderService) {
          container = createTestContainer(
            storage: storage,
            uid: uid,
            displayName: displayName,
            reminders: reminders,
            settingsNotifier: settingsNotifier,
            groupsNotifier: groupsNotifier,
            sharingService: sharingService,
          );

          return container!;
        },
      ),
    );

    await pumpAuthenticatedSession(tester);

    expect(container, isNotNull);

    // Ignora le eventuali pubblicazioni iniziali.
    sharingService.publishCalls = 0;

    // Simula il ritorno dell'app in primo piano.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    await tester.pump();

    expect(sharingService.publishCalls, 1);

    await tester.pumpWidget(const SizedBox());
  });
}
