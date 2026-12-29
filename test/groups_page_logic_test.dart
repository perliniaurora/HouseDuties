
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_data.dart';

import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/group_members_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/screens/groups/groups_page.dart';

const _first = HomeGroup(
  id: 'group-a',
  name: 'Our sweet home',
  location: 'Parma',
);

const _second = HomeGroup(
  id: 'group-b',
  name: 'Second home',
  location: 'Milano',
);


class _TestGroups extends HomeGroupsNotifier {
  bool failAdd = false;
  bool failJoin = false;
  bool joinResult = true;
  bool failUpdate = false;
  bool failDelete = false;

  int addCalls = 0;
  int joinCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;

  String? lastName;
  String? lastLocation;
  String? lastGroupId;

  @override
  HomeGroupsState build() => const HomeGroupsState(
    groups: [_first, _second],
    activeGroup: _first,
  );

  @override
  void selectGroup(HomeGroup group) {
    state = HomeGroupsState(
      groups: state.groups,
      activeGroup: group,
    );
  }

  @override
  Future<void> addGroup(String name, String location) async {
    addCalls++;
    lastName = name;
    lastLocation = location;

    if (failAdd) throw Exception('Add failed');

    const created = HomeGroup(
      id: 'group-new',
      name: 'New home',
      location: 'Roma',
    );

    state = HomeGroupsState(
      groups: [...state.groups, created],
      activeGroup: created,
    );
  }

  @override
  Future<bool> joinGroup(String groupId) async {
    joinCalls++;
    lastGroupId = groupId;

    if (failJoin) throw Exception('Join failed');
    if (!joinResult) return false;

    final group = state.groups.where((g) => g.id == groupId);
    if (group.isNotEmpty) {
      state = HomeGroupsState(
        groups: state.groups,
        activeGroup: group.first,
      );
    }

    return true;
  }

  @override
  Future<void> updateGroup(
    HomeGroup group, {
    required String name,
    required String location,
  }) async {
    updateCalls++;

    if (failUpdate) throw Exception('Update failed');

    final updated = HomeGroup(
      id: group.id,
      name: name,
      location: location,
    );

    state = HomeGroupsState(
      groups: [
        for (final g in state.groups)
          if (g.id == group.id) updated else g,
      ],
      activeGroup: state.activeGroup?.id == group.id
          ? updated
          : state.activeGroup,
    );
  }

  @override
  Future<void> deleteGroup(HomeGroup group) async {
    deleteCalls++;

    if (failDelete) throw Exception('Delete failed');

    final remaining = state.groups.where((g) => g.id != group.id).toList();

    state = HomeGroupsState(
      groups: remaining,
      activeGroup: state.activeGroup?.id == group.id
          ? (remaining.isEmpty ? null : remaining.first)
          : state.activeGroup,
    );
  }
}


class _TestMembers extends GroupMembersNotifier {
  bool removeCalled = false;
  bool failRemove = false;
  GroupMember? removedMember;

  @override
  GroupMembersMap build() => const {
    'group-a': [
      GroupMember(uid: 'bianca', name: 'Bianca'),
      GroupMember(uid: 'alessia', name: 'Alessia'),
    ],
    'group-b': [
      GroupMember(uid: 'marco', name: 'Marco'),
    ],
  };

  @override
  Future<void> removeMember(
    HomeGroup group,
    GroupMember member,
  ) async {
    removeCalled = true;
    removedMember = member;

    if (failRemove) {
      throw Exception('Remove failed');
    }
  }
}

void main() {
  Future<ProviderContainer> pumpGroupsPage(
  WidgetTester tester, {
  ValueChanged<HomeGroup>? onGroupSelected,
  GlobalKey<NavigatorState>? navigatorKey,
}) async {
    final container = ProviderContainer(overrides: [
  currentUserIdProvider.overrideWithValue('alessia'),
  homeGroupsProvider.overrideWith(_TestGroups.new),
  groupMembersProvider.overrideWith(_TestMembers.new),
  groupMembersForGroupProvider.overrideWith(
    (ref, groupId) => Stream.value(const <GroupMember>[]),
  ),
]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          home: Scaffold(
            body: GroupsPage(onGroupSelected: onGroupSelected),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('Displays groups and their members', (tester) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    expect(find.text('My Groups'), findsOneWidget);
    expect(find.text('Our sweet home'), findsOneWidget);
    expect(find.text('Second home'), findsOneWidget);
    expect(find.text('Parma'), findsOneWidget);
    expect(find.text('Milano'), findsOneWidget);
    expect(find.text('Bianca'), findsOneWidget);
    expect(find.text('Alessia'), findsOneWidget);
    expect(find.text('Marco'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
  });

  testWidgets('Selecting a group updates the active group', (
    tester,
  ) async {
    HomeGroup? selected;

    final container = await pumpGroupsPage(
      tester,
      onGroupSelected: (group) => selected = group,
    );
    addTearDown(container.dispose);

    await tester.tap(find.text('Second home'));
    await tester.pumpAndSettle();

    expect(
      container.read(homeGroupsProvider).activeGroup,
      _second,
    );
    expect(selected, _second);
  });

  testWidgets('Opening a group QR code displays its dialog', (
    tester,
  ) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    await tester.tap(find.byTooltip('Show QR code').first);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('Confirming member removal calls the notifier', (
    tester,
  ) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    await tester.tap(find.byTooltip('Remove roommate').first);
    await tester.pumpAndSettle();

    expect(find.text('Remove roommate'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);

    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();

    final notifier = container.read(groupMembersProvider.notifier)
        as _TestMembers;

    expect(notifier.removeCalled, isTrue);
    expect(notifier.removedMember?.uid, 'bianca');
    expect(
      find.text('Removed Bianca from Our sweet home.'),
      findsOneWidget,
    );
  });

  testWidgets('Cancelling member removal does not call the notifier', (
    tester,
  ) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    await tester.tap(find.byTooltip('Remove roommate').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    final notifier = container.read(groupMembersProvider.notifier)
        as _TestMembers;

    expect(notifier.removeCalled, isFalse);
  });

  testWidgets('Creating a group validates required fields', (tester) async {
  final container = await pumpGroupsPage(tester);

  await tester.tap(find.text('Create group'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Create & Enter'));
  await tester.pumpAndSettle();

  expect(find.text('Enter a group name.'), findsOneWidget);
  expect(find.text('Enter a location.'), findsOneWidget);
  expect(
  (container.read(homeGroupsProvider.notifier) as _TestGroups).addCalls,
  0,
);
});

testWidgets('Creating a group submits trimmed values', (tester) async {
  HomeGroup? selected;
  final container = await pumpGroupsPage(
    tester,
    onGroupSelected: (group) => selected = group,
  );

  await tester.tap(find.text('Create group'));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group name'),
    '  New home  ',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Location'),
    '  Roma  ',
  );

  await tester.tap(find.text('Create & Enter'));
  await tester.pump();
await tester.pump(const Duration(milliseconds: 500));

  final notifier = container.read(homeGroupsProvider.notifier) as _TestGroups;

  expect(notifier.addCalls, 1);
  expect(notifier.lastName, 'New home');
  expect(notifier.lastLocation, 'Roma');
  expect(selected?.id, 'group-new');
});

testWidgets('Creating a group can be cancelled', (tester) async {
  final container = await pumpGroupsPage(tester);

  await tester.tap(find.text('Create group'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  final notifier = container.read(homeGroupsProvider.notifier) as _TestGroups;

  expect(notifier.addCalls, 0);
  expect(find.text('New Home Group'), findsNothing);
});

testWidgets('Editing a group can be cancelled', (tester) async {
  final container = await pumpGroupsPage(tester);
  addTearDown(container.dispose);

  await tester.tap(find.byIcon(Icons.more_vert).first);
await tester.pumpAndSettle();
  await tester.pumpAndSettle();

  await tester.tap(find.text('Edit group'));
  await tester.pumpAndSettle();

  expect(find.text('Edit group'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  final notifier =
      container.read(homeGroupsProvider.notifier) as _TestGroups;

  expect(notifier.updateCalls, 0);
  expect(find.byType(Dialog), findsNothing);
});

testWidgets('Editing a group validates required fields', (tester) async {
  final container = await pumpGroupsPage(tester);
  addTearDown(container.dispose);

  await tester.tap(find.byIcon(Icons.more_vert).first);
await tester.pumpAndSettle();
  await tester.pumpAndSettle();

  await tester.tap(find.text('Edit group'));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group name'),
    '',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Location'),
    '',
  );

  await tester.tap(find.text('Save'));
  await tester.pump();

  expect(find.text('Enter a name'), findsOneWidget);
  expect(find.text('Enter a location'), findsOneWidget);

  final notifier =
      container.read(homeGroupsProvider.notifier) as _TestGroups;

  expect(notifier.updateCalls, 0);
});

testWidgets('Editing a group saves updated values', (tester) async {
  HomeGroup? selected;

  final container = await pumpGroupsPage(
    tester,
    onGroupSelected: (group) => selected = group,
  );
  addTearDown(container.dispose);

  await tester.tap(find.byIcon(Icons.more_vert).first);
await tester.pumpAndSettle();
  await tester.pumpAndSettle();

  await tester.tap(find.text('Edit group'));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group name'),
    'Updated home',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Location'),
    'Bologna',
  );

  await tester.tap(find.text('Save'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  final notifier =
      container.read(homeGroupsProvider.notifier) as _TestGroups;

  expect(notifier.updateCalls, 1);
  expect(container.read(homeGroupsProvider).activeGroup?.name, 'Updated home');
  expect(container.read(homeGroupsProvider).activeGroup?.location, 'Bologna');
  expect(selected?.name, 'Updated home');
  expect(find.text('Group updated.'), findsOneWidget);
});


  testWidgets('Joining a group can be cancelled', (tester) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    await tester.tap(find.text('Join with ID'));
    await tester.pumpAndSettle();

    expect(find.text('Join Home Group'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    final notifier =
        container.read(homeGroupsProvider.notifier) as _TestGroups;

    expect(notifier.joinCalls, 0);
    expect(find.text('Join Home Group'), findsNothing);
  });

  testWidgets('Joining a group validates an empty ID', (tester) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    await tester.tap(find.text('Join with ID'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Join'));
    await tester.pump();

    expect(find.text('Enter a group ID.'), findsOneWidget);

    final notifier =
        container.read(homeGroupsProvider.notifier) as _TestGroups;

    expect(notifier.joinCalls, 0);
  });

  testWidgets('Joining a group submits a trimmed ID', (tester) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    await tester.tap(find.text('Join with ID'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Group ID'),
      '  group-b  ',
    );

    await tester.tap(find.text('Join'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final notifier =
        container.read(homeGroupsProvider.notifier) as _TestGroups;

    expect(notifier.joinCalls, 1);
    expect(notifier.lastGroupId, 'group-b');
  });


  testWidgets('Joining a group unsuccessfully shows an error', (tester) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    final notifier =
        container.read(homeGroupsProvider.notifier) as _TestGroups;
    notifier.joinResult = false;

    await tester.tap(find.text('Join with ID'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Group ID'),
      'unknown-group',
    );

    await tester.tap(find.text('Join'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('Could not join group. Check the invite ID or permissions.'),
      findsOneWidget,
    );
    expect(notifier.joinCalls, 1);
  });

  testWidgets('Joining a group with an exception shows an error', (
    tester,
  ) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    final notifier =
        container.read(homeGroupsProvider.notifier) as _TestGroups;
    notifier.failJoin = true;

    await tester.tap(find.text('Join with ID'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Group ID'),
      'group-b',
    );

    await tester.tap(find.text('Join'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('Could not join group. Please try again.'),
      findsOneWidget,
    );
    expect(notifier.joinCalls, 1);
  });

  testWidgets('Joining a group before synchronization shows a message', (
    tester,
  ) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    final notifier =
        container.read(homeGroupsProvider.notifier) as _TestGroups;
    notifier.joinResult = true;

    await tester.tap(find.text('Join with ID'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Group ID'),
      'group-not-synced',
    );

    await tester.tap(find.text('Join'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      find.text('Group joined. Waiting for synchronization.'),
      findsOneWidget,
    );
    expect(notifier.lastGroupId, 'group-not-synced');
  });


  testWidgets('Deleting a group can be cancelled', (tester) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete group'));
    await tester.pumpAndSettle();

    expect(find.text('Delete "Our sweet home"? This will remove shared access and all group data.'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    final notifier =
        container.read(homeGroupsProvider.notifier) as _TestGroups;

    expect(notifier.deleteCalls, 0);
    expect(find.text('Our sweet home'), findsOneWidget);
  });


  testWidgets('Deleting a group removes it and selects the next group', (
    tester,
  ) async {
    HomeGroup? selected;

    final container = await pumpGroupsPage(
      tester,
      onGroupSelected: (group) => selected = group,
    );
    addTearDown(container.dispose);

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete group'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final notifier =
        container.read(homeGroupsProvider.notifier) as _TestGroups;

    expect(notifier.deleteCalls, 1);
    expect(
      container.read(homeGroupsProvider).groups.any(
        (group) => group.id == 'group-a',
      ),
      isFalse,
    );
    expect(selected?.id, 'group-b');
    expect(find.text('Deleted "Our sweet home".'), findsOneWidget);
  });


  testWidgets('Deleting a group with an error shows a message', (
    tester,
  ) async {
    final container = await pumpGroupsPage(tester);
    addTearDown(container.dispose);

    final notifier =
        container.read(homeGroupsProvider.notifier) as _TestGroups;
    notifier.failDelete = true;

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete group'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(notifier.deleteCalls, 1);
    expect(
      find.text('Could not delete group. Check permissions.'),
      findsOneWidget,
    );
    expect(find.text('Our sweet home'), findsOneWidget);
  });


testWidgets('Editing a group with an error shows a message', (
  tester,
) async {
  final container = await pumpGroupsPage(tester);
  addTearDown(container.dispose);

  final notifier =
      container.read(homeGroupsProvider.notifier) as _TestGroups;
  notifier.failUpdate = true;

  await tester.tap(find.byIcon(Icons.more_vert).first);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Edit group'));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group name'),
    'Updated home',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Location'),
    'Bologna',
  );

  await tester.tap(find.text('Save'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  expect(notifier.updateCalls, 1);
  expect(
    find.text('Could not update group. Check permissions.'),
    findsOneWidget,
  );
  expect(find.text('Our sweet home'), findsOneWidget);
});


testWidgets('Creating a group with an error shows a message', (
  tester,
) async {
  final container = await pumpGroupsPage(tester);
  addTearDown(container.dispose);

  final notifier =
      container.read(homeGroupsProvider.notifier) as _TestGroups;
  notifier.failAdd = true;

  await tester.tap(find.text('Create group'));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group name'),
    'New home',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Location'),
    'Roma',
  );

  await tester.tap(find.text('Create & Enter'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  expect(notifier.addCalls, 1);
  expect(
    find.text('Could not create group. Please try again.'),
    findsOneWidget,
  );
  expect(find.text('New home'), findsNothing);
});


testWidgets('Removing a member with an error shows a message', (
  tester,
) async {
  final container = await pumpGroupsPage(tester);
  addTearDown(container.dispose);

  final notifier =
      container.read(groupMembersProvider.notifier) as _TestMembers;
  notifier.failRemove = true;

  await tester.tap(find.byTooltip('Remove roommate').first);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Remove').last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  expect(notifier.removeCalled, isTrue);
  expect(
    find.text('Could not remove roommate. Check group permissions.'),
    findsOneWidget,
  );
});


testWidgets('Creating a group submits with the keyboard', (
  tester,
) async {
  final container = await pumpGroupsPage(tester);
  addTearDown(container.dispose);

  await tester.tap(find.text('Create group'));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group name'),
    'Keyboard home',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Location'),
    'Roma',
  );

  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  final notifier =
      container.read(homeGroupsProvider.notifier) as _TestGroups;

  expect(notifier.addCalls, 1);
  expect(notifier.lastName, 'Keyboard home');
  expect(notifier.lastLocation, 'Roma');
});

testWidgets('Joining a group submits with the keyboard', (tester) async {
  final container = await pumpGroupsPage(tester);
  addTearDown(container.dispose);

  await tester.tap(find.text('Join with ID'));
  await tester.pumpAndSettle();

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group ID'),
    'group-b',
  );

  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  final notifier =
      container.read(homeGroupsProvider.notifier) as _TestGroups;

  expect(notifier.joinCalls, 1);
  expect(notifier.lastGroupId, 'group-b');
});

testWidgets('Scanning a group QR code opens the scanner', (
  tester,
) async {
  final navigatorKey = GlobalKey<NavigatorState>();

  final container = await pumpGroupsPage(
    tester,
    navigatorKey: navigatorKey,
  );
  addTearDown(container.dispose);

  await tester.tap(find.text('Scan QR code'));
  await tester.pumpAndSettle();

  expect(find.text('Scan QR code'), findsOneWidget);
  expect(find.textContaining('Point your camera'), findsOneWidget);

  navigatorKey.currentState!.pop<String>('group-b');
  await tester.pumpAndSettle();

  final notifier =
      container.read(homeGroupsProvider.notifier) as _TestGroups;

  expect(notifier.joinCalls, 1);
  expect(notifier.lastGroupId, 'group-b');
});
  
}
