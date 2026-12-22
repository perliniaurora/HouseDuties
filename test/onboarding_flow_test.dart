import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/app/app_theme.dart';
import 'package:house_duties/auth/auth_gate.dart';
import 'package:house_duties/auth/group_gate.dart';
import 'package:house_duties/models/group_data.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/auth_providers.dart';
import 'package:house_duties/providers/group_members_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/screens/groups/first_launch_gate.dart';
import 'package:house_duties/screens/groups/group_setup_page.dart';
import 'package:house_duties/services/intro_preferences.dart';


Future<void> _settleWidgetTest(WidgetTester tester) async {
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 5),
  );
}

const _group = HomeGroup(id: 'a', name: 'Our home', location: 'Parma');

class _TestGroups extends HomeGroupsNotifier {
  final HomeGroupsState initial;

  _TestGroups(this.initial);

  @override
  HomeGroupsState build() => initial;

  void replace(HomeGroupsState next) => state = next;

  int creations = 0;

  @override
  Future<void> addGroup(String name, String location) async {
    creations++;
    final created = HomeGroup(id: 'created', name: name, location: location);
    state = HomeGroupsState(groups: [created], activeGroup: created);
  }
}

class _TestMembers extends GroupMembersNotifier {
  @override
  GroupMembersMap build() => {};
}

Widget _app(Widget home) =>
    MaterialApp(theme: AppTheme.light, darkTheme: AppTheme.dark, home: home);

void main() {
  test(
    'Intro completion persists independently of authenticated storage',
    () async {
      final directory = await Directory.systemTemp.createTemp('intro-test-');
      try {
        final marker = File('${directory.path}/intro');
        final first = await IntroPreferences.openAt(marker);
        expect(first.hasSeenIntro, isFalse);
        await first.markSeen();
        expect(first.hasSeenIntro, isTrue);
        final afterRestart = await IntroPreferences.openAt(marker);
        expect(afterRestart.hasSeenIntro, isTrue);
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Fresh install shows one intro and then login in $mode', (
      tester,
    ) async {
      final preferences = IntroPreferences.inMemory();
      Widget app() => MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: FirstLaunchGate(
          preferences: preferences,
          authScreen: const Scaffold(body: Text('Login marker')),
        ),
      );
      await tester.pumpWidget(app());
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('Login marker'), findsNothing);
      await tester.tap(find.text('Get started'));
      await _settleWidgetTest(tester);
      expect(preferences.hasSeenIntro, isTrue);
      expect(find.text('Login marker'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app());
      expect(find.text('Get started'), findsNothing);
      expect(find.text('Login marker'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Auth errors are not replaced with the welcome screen', (
    tester,
  ) async {
    final authEvents = StreamController<User?>.broadcast(sync: true);
    addTearDown(() {
      if (!authEvents.isClosed) unawaited(authEvents.close());
    });
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [authStateProvider.overrideWith((ref) => authEvents.stream)],
        child: AuthGate(
          introPreferences: IntroPreferences.inMemory(),
          appBuilder: _app,
          home: const Text('Home marker'),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Get started'), findsNothing);
    expect(authEvents.hasListener, isTrue);
    authEvents.addError(StateError('Network unavailable'));
    await _settleWidgetTest(tester);
    expect(find.text('Could not restore your session.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Home marker'), findsNothing);
    expect(find.text('Get started'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    if (!authEvents.isClosed) unawaited(authEvents.close());
    await tester.pump();
  });

  testWidgets(
    'Group gate waits for synchronization and verified active membership',
    (tester) async {
      final groups = _TestGroups(
        const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.loading,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeGroupsProvider.overrideWith(() => groups),
            groupMembersProvider.overrideWith(_TestMembers.new),
            currentUserIdProvider.overrideWithValue('uid'),
          ],
          child: GroupGate(
            appBuilder: _app,
            home: const Scaffold(body: Text('Home marker')),
          ),
        ),
      );
      expect(find.text('Checking your groups...'), findsOneWidget);
      expect(find.text('Home marker'), findsNothing);

      groups.replace(
        const HomeGroupsState(
          groups: [_group],
          activeGroup: _group,
          syncStatus: GroupSyncStatus.failed,
        ),
      );
      await _settleWidgetTest(tester);
      expect(
        find.text('Could not load your groups. Check your connection.'),
        findsOneWidget,
      );
      expect(find.text('Home marker'), findsNothing);

      groups.replace(const HomeGroupsState(groups: [], activeGroup: null));
      await _settleWidgetTest(tester);
      expect(find.byType(GroupSetupPage), findsOneWidget);
      expect(find.text('Create group'), findsOneWidget);
      expect(find.text('Join with ID'), findsOneWidget);
      expect(find.text('Scan QR code'), findsOneWidget);
      expect(find.text('Home marker'), findsNothing);

      groups.replace(const HomeGroupsState(groups: [], activeGroup: _group));
      await _settleWidgetTest(tester);
      expect(find.byType(GroupSetupPage), findsOneWidget);
      expect(find.text('Home marker'), findsNothing);

      groups.replace(
        const HomeGroupsState(groups: [_group], activeGroup: _group),
      );
      await _settleWidgetTest(tester);
      expect(find.text('Home marker'), findsOneWidget);
      expect(find.byType(GroupSetupPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Create and Enter validates input and reaches Home without a dialog',
    (tester) async {
      final groups = _TestGroups(
        const HomeGroupsState(groups: [], activeGroup: null),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeGroupsProvider.overrideWith(() => groups),
            groupMembersProvider.overrideWith(_TestMembers.new),
            currentUserIdProvider.overrideWithValue('uid'),
          ],
          child: GroupGate(
            appBuilder: _app,
            home: const Scaffold(body: Text('Home marker')),
          ),
        ),
      );
      await tester.tap(find.text('Create group'));
      await _settleWidgetTest(tester);
      final submit = find.widgetWithText(FilledButton, 'Create & Enter');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await _settleWidgetTest(tester);
      expect(groups.creations, 0);
      expect(find.text('Enter a group name.'), findsOneWidget);
      expect(find.text('Enter a location.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(0), ' New home ');
      await tester.enterText(find.byType(TextFormField).at(1), ' Parma ');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await _settleWidgetTest(tester);
      expect(groups.creations, 1);
      expect(find.text('Home marker'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
