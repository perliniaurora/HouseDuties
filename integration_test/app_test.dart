import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:house_duties/main.dart' as app;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:house_duties/models/calendar_schedule.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shopping_group_data.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/models/shift_exchange.dart';
import 'package:house_duties/services/shift_exchange_service.dart';
import 'package:house_duties/services/sync_service.dart';
import 'package:house_duties/utils/schedule_dates.dart';
import 'package:house_duties/utils/shopping_balance_calculator.dart';

const _testPassword = 'TestPassword123!';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('HouseDuties integration tests', () {
    testWidgets(
      '01 - A new user can register, create a group and save it to Firestore',
      (tester) async {
        await app.main();
        await FirebaseAuth.instance.signOut();
        await tester.pumpAndSettle();
        await _openRegistration(tester);
        final email = _email('register');
        await _fillRegistration(tester, email, 'Registration Test');
        await _waitForText(tester, 'Set up your home');
        expect(find.text('Set up your home'), findsOneWidget);
        await tester.tap(find.text('Create group'));
        await tester.pumpAndSettle();
        await _fillGroupForm(tester, 'Registration Group');
        await tester.tap(find.text('Create & Enter'));
        await tester.pumpAndSettle();
        expect(find.text('Registration Group'), findsOneWidget);
        final user = FirebaseAuth.instance.currentUser!;
        final groups = await FirebaseFirestore.instance
            .collection('groups')
            .where('memberUids', arrayContains: user.uid)
            .get();
        final matches = groups.docs.where(
          (doc) =>
              doc.data()['name'] == 'Registration Group' &&
              doc.data()['location'] == 'Jesi',
        );
        expect(matches, isNotEmpty);
        final data = matches.first.data();
        expect(data['ownerId'], user.uid);
        expect(data['memberUids'], contains(user.uid));
        expect(data.containsKey('cleaningTasks'), isTrue);
        expect(data.containsKey('shoppingList'), isTrue);
        expect(data.containsKey('calendarSchedule'), isTrue);
      },
    );

    testWidgets('02 - A user can login and logout', (tester) async {
      await app.main();
      await FirebaseAuth.instance.signOut();
      await tester.pumpAndSettle();
      if (find.text('Get started').evaluate().isNotEmpty) {
        await tester.tap(find.text('Get started'));
        await tester.pumpAndSettle();
      }
      final email = _email('login');
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: _testPassword,
      );
      await FirebaseAuth.instance.signOut();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), email);
      await tester.enterText(find.byType(TextFormField).at(1), _testPassword);
      await tester.tap(find.text('Login'));
      await tester.pump();
      await _waitForCondition(
        tester,
        () => FirebaseAuth.instance.currentUser?.email == email,
      );
      expect(FirebaseAuth.instance.currentUser?.email, email);
      await FirebaseAuth.instance.signOut();
      await tester.pumpAndSettle();
      expect(FirebaseAuth.instance.currentUser, isNull);
    });

    testWidgets('03 - A user can request a password reset', (tester) async {
      await app.main();
      await FirebaseAuth.instance.signOut();
      await tester.pumpAndSettle();
      if (find.text('Get started').evaluate().isNotEmpty) {
        await tester.tap(find.text('Get started'));
        await tester.pumpAndSettle();
      }
      final email = _email('reset');
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: _testPassword,
      );
      await FirebaseAuth.instance.signOut();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(0), email);
      await tester.tap(find.text('Forgot password?'));
      await tester.pump();
      await _waitForText(
        tester,
        'If an account exists, a password reset email will be sent.',
      );
      expect(
        find.text('If an account exists, a password reset email will be sent.'),
        findsOneWidget,
      );
    });

    testWidgets('04 - A user can edit household group details', (tester) async {
      await _registerAndCreateGroup(tester, 'group_edit');
      await _openDrawerPage(tester, 'Groups');
      final groupCard = find.ancestor(
  of: find.textContaining('Invite ID:'),
  matching: find.byType(Card),
).first;

final groupMenu = find.descendant(
  of: groupCard,
  matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
);

await tester.ensureVisible(groupMenu);
await tester.tap(groupMenu);
await tester.pumpAndSettle();
      await tester.tap(find.text('Edit group'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Group name'),
        'Updated House',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Location'),
        'Rome',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Updated House'), findsOneWidget);
      expect(find.text('Rome'), findsOneWidget);
      expect(find.text('Group updated.'), findsOneWidget);
    });

    testWidgets('05 - A user can view the group invite QR code', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'group_qr');
      await _openDrawerPage(tester, 'Groups');
      expect(find.textContaining('Invite ID:'), findsOneWidget);
      final qrButton = find.byTooltip('Show QR code');
await tester.ensureVisible(qrButton);
await tester.tap(qrButton);
await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });

    testWidgets('06 - A user can open the join-group dialog', (tester) async {
      await _registerAndCreateGroup(tester, 'group_join');
      await _openDrawerPage(tester, 'Groups');
      await tester.tap(find.text('Join with ID'));
      await tester.pumpAndSettle();
      expect(find.text('Join Home Group'), findsOneWidget);
      expect(find.text('Group ID'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('07 - A user can create a room and a custom cleaning task', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'clean_custom');
      await _openTab(tester, 'Tasks');
      await tester.tap(find.text('Create custom task'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Integration Kitchen',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Clean integration table',
      );
      await tester.tap(find.text('Add task'));
      await tester.pumpAndSettle();
      expect(find.text('Integration Kitchen'), findsOneWidget);
      expect(find.text('Clean integration table'), findsOneWidget);
    });

    testWidgets('08 - A user can add a task to an existing room', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'clean_add_task');
      await _createRoom(tester, 'Kitchen');
      final addTaskButton = find.text('Add Task').first;
final roomList = find.byType(ListView).last;

await tester.drag(roomList, const Offset(0, -400));
await tester.pumpAndSettle();
await tester.ensureVisible(addTaskButton);
await tester.pumpAndSettle();
await tester.tap(addTaskButton);
      await tester.pumpAndSettle();
      expect(find.text('Add task to Kitchen'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Clean the table');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Clean the table'), findsOneWidget);
    });

    testWidgets('09 - A user can import suggested cleaning tasks', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'clean_suggested');
      await _openTab(tester, 'Tasks');
      expect(find.text('No cleaning tasks yet'), findsOneWidget);
      await tester.tap(find.text('Add suggested tasks'));
      await tester.pumpAndSettle();
      await _waitForText(tester, 'Tasks by room');
      expect(find.text('Kitchen'), findsOneWidget);
      expect(find.text('Bathroom'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Living Room'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Living Room'), findsOneWidget);
      expect(find.text('Sweep and mop the floor'), findsWidgets);
    });

    testWidgets('10 - A user can rename a room', (tester) async {
      await _registerAndCreateGroup(tester, 'clean_rename');
      await _createRoom(tester, 'Bedroom');
      final roomCard = find.ancestor(
  of: find.text('Bedroom'),
  matching: find.byType(Card),
).first;

final roomMenu = find.descendant(
  of: roomCard,
  matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
);

await tester.ensureVisible(roomMenu);
await tester.tap(roomMenu);
await tester.pumpAndSettle();
      await tester.tap(find.text('Rename room'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Main Bedroom');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Main Bedroom'), findsOneWidget);
      expect(find.text('Bedroom'), findsNothing);
    });

    testWidgets('11 - A user can open the household schedule', (tester) async {
      await _registerAndCreateGroup(tester, 'schedule_open');
      await _openTab(tester, 'Schedule');
      await _waitForText(tester, 'Auto-generate');
      expect(find.text('Absences'), findsOneWidget);
      expect(find.text('Schedule'), findsWidgets);
    });

    testWidgets('12 - A user can open and save a new cleaning shift', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'schedule_add');
      await _createRoom(tester, 'Kitchen');
      await _openTab(tester, 'Schedule');
      await tester.tap(find.text('Add Shift').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Add Shift -'), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kitchen').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
      await tester.pumpAndSettle();
      final currentName =
          FirebaseAuth.instance.currentUser?.displayName ??
          'schedule_add Integration Test';
      await tester.tap(find.text(currentName).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Shift'));
      await tester.pumpAndSettle();
      expect(find.text('Kitchen'), findsWidgets);
    });

    testWidgets(
      '13 - A user can open the automatic shift-generation settings',
      (tester) async {
        await _registerAndCreateGroup(tester, 'schedule_generate');
        await _createRoom(tester, 'Kitchen');
        await _openTab(tester, 'Schedule');
        await tester.tap(find.text('Auto-generate'));
        await tester.pumpAndSettle();
        expect(find.text('Auto-generate shifts'), findsOneWidget);
        expect(find.text('Cleanings per room this week'), findsOneWidget);
        expect(find.text('Avoid Italian public holidays'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets('14 - A user can open and save the absences dialog', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'schedule_absence');
      await _openTab(tester, 'Schedule');
      await tester.tap(find.text('Absences'));
      await tester.pumpAndSettle();
      expect(find.text('Absences & vacations'), findsOneWidget);
      expect(find.text('Your upcoming absences'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });

    testWidgets('15 - A user can change the schedule week display', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'schedule_week');
      await _openTab(tester, 'Schedule');
      final toggle = find.byType(SwitchListTile).first;
      expect(toggle, findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Show all week'), findsOneWidget);
    });

    testWidgets('16 - A user can add a product to the shopping list', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'shopping_add');
      await _openTab(tester, 'To buy');
      await _addProduct(tester, 'Integration detergent', '3');
      expect(find.text('Integration detergent'), findsOneWidget);
      expect(find.textContaining('Quantity: 3'), findsOneWidget);
    });

    testWidgets('17 - A user can edit a product in the shopping list', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'shopping_edit');
      await _openTab(tester, 'To buy');
      await _addProduct(tester, 'Milk', '2');
      await _openPopupMenuFor(tester, 'Milk');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit product'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), 'Oat milk');
      await tester.enterText(find.byType(TextField).at(1), '3');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Oat milk'), findsOneWidget);
      expect(find.text('Milk'), findsNothing);
      expect(find.textContaining('Quantity: 3'), findsOneWidget);
    });

    testWidgets('18 - A user can delete a product from the shopping list', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'shopping_delete');
      await _openTab(tester, 'To buy');
      await _addProduct(tester, 'Bread', '1');
      await _openPopupMenuFor(tester, 'Bread');
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete product?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Bread'), findsNothing);
      expect(find.text('No products to buy.'), findsOneWidget);
    });

    testWidgets('19 - A user can register and undo a shopping purchase', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'shopping_purchase');
      await _openTab(tester, 'To buy');
      await _addProduct(tester, 'Coffee', '1');
      await tester.tap(find.text('Register purchase').last);
      await tester.pumpAndSettle();
      expect(find.text('Register purchase'), findsWidgets);
      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'Total price',
        ),
        '12.50',
      );
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm purchase'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Coffee x1'), findsOneWidget);
      await _openPopupMenuFor(tester, 'Coffee x1');
      await tester.tap(find.text('Move back to To buy'));
      await tester.pumpAndSettle();
      expect(find.text('Undo purchase?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Undo purchase'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shopping List'));
      await tester.pumpAndSettle();
      expect(find.text('Coffee'), findsOneWidget);
    });

    testWidgets('20 - A user can view shopping balances', (tester) async {
      await _registerAndCreateGroup(tester, 'shopping_balances');
      await _openTab(tester, 'To buy');
      await tester.tap(find.text('Balances'));
      await tester.pumpAndSettle();
      expect(find.text('Your balance'), findsOneWidget);
      expect(find.text('Group balances'), findsOneWidget);
      expect(find.text('All balances are settled.'), findsOneWidget);
    });

    testWidgets('21 - A user can view the repayment history', (tester) async {
      await _registerAndCreateGroup(tester, 'shopping_repayments');
      await _openTab(tester, 'To buy');
      await tester.tap(find.text('Balances'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Repayment history'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Repayment history'), findsOneWidget);
      expect(find.text('No repayments recorded.'), findsOneWidget);
    });

    testWidgets('22 - A user can update their personal profile', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'account_profile');
      await _openDrawerPage(tester, 'Account');
      expect(find.text('My Account'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        'Updated Test User',
      );
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Updated Test User'), findsWidgets);
      expect(find.text('Profile updated successfully.'), findsOneWidget);
    });

    testWidgets('23 - A user can open the change-password form', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'account_password');
      await _openDrawerPage(tester, 'Account');
      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();
      expect(find.text('Current password'), findsOneWidget);
      expect(find.text('New password'), findsOneWidget);
      expect(find.text('Confirm new password'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('24 - The home page displays household and activity sections', (
      tester,
    ) async {
      await _registerAndCreateGroup(tester, 'home_activity');
      expect(find.text('HouseDuties'), findsOneWidget);
      expect(find.text('Our household'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('House activity'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('House activity'), findsOneWidget);
    });
  });

testWidgets('25 - A user can open the weather page', (tester) async {
  await _registerAndCreateGroup(tester, 'weather_open');
  await _openTab(tester, 'Weather');
  expect(find.text('Weather'), findsWidgets);
  expect(find.text('Weather for Jesi'), findsOneWidget);
});

testWidgets('26 - A user can open notification settings', (tester) async {
  await _registerAndCreateGroup(tester, 'notifications_open');
  await _openDrawerPage(tester, 'Notifications');
  expect(find.text('Notifications'), findsOneWidget);
  expect(find.text('Daily reminders'), findsOneWidget);
  expect(find.text('Weather alerts'), findsOneWidget);
  expect(find.text('Every day at 8:00 AM'), findsOneWidget);
});

testWidgets('27 - A user can copy the group invite ID', (tester) async {
  await _registerAndCreateGroup(tester, 'group_copy');
  await _openDrawerPage(tester, 'Groups');
  final copyButton = find.byTooltip('Copy Group ID');
  await tester.ensureVisible(copyButton);
  await tester.tap(copyButton);
  await tester.pumpAndSettle();
  expect(
    find.text('Invite ID copied! Share it with your roommates.'),
    findsOneWidget,
  );
});

testWidgets('28 - A user can rename a cleaning task', (tester) async {
  await _registerAndCreateGroup(tester, 'clean_rename_task');
  await _createRoom(tester, 'Kitchen');

  final addTaskButton = find.text('Add Task').first;
  final roomList = find.byType(ListView).last;

  await tester.drag(roomList, const Offset(0, -400));
  await tester.pumpAndSettle();
  await tester.ensureVisible(addTaskButton);
  await tester.tap(addTaskButton);
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byType(TextField).first,
    'Original cleaning task',
  );
  await tester.tap(find.text('Add'));
  await tester.pumpAndSettle();

  final roomCard = find.ancestor(
    of: find.text('Kitchen'),
    matching: find.byType(Card),
  ).first;

  final roomMenu = find.descendant(
    of: roomCard,
    matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
  );

  await tester.ensureVisible(roomMenu);
  await tester.tap(roomMenu);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Manage tasks'));
  await tester.pumpAndSettle();

  await tester.tap(find.byTooltip('Rename task'));
  await tester.pumpAndSettle();

  expect(find.text('Rename task'), findsOneWidget);

  await tester.enterText(
    find.byType(TextField).last,
    'Updated cleaning task',
  );

  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();

  expect(find.text('Updated cleaning task'), findsWidgets);
  expect(find.text('Original cleaning task'), findsNothing);
});

testWidgets('29 - A user can delete a cleaning task', (tester) async {
  await _registerAndCreateGroup(tester, 'clean_delete_task');
  await _createRoom(tester, 'Kitchen');

  final addTaskButton = find.text('Add Task').first;
  final roomList = find.byType(ListView).last;

  await tester.drag(roomList, const Offset(0, -400));
  await tester.pumpAndSettle();
  await tester.ensureVisible(addTaskButton);
  await tester.tap(addTaskButton);
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byType(TextField).first,
    'Task to delete',
  );
  await tester.tap(find.text('Add'));
  await tester.pumpAndSettle();

  final roomCard = find.ancestor(
    of: find.text('Kitchen'),
    matching: find.byType(Card),
  ).first;

  final roomMenu = find.descendant(
    of: roomCard,
    matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
  );

  await tester.ensureVisible(roomMenu);
  await tester.tap(roomMenu);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Manage tasks'));
  await tester.pumpAndSettle();

  await tester.tap(find.byTooltip('Delete task'));
  await tester.pumpAndSettle();

  expect(find.text('Task to delete'), findsNothing);
  expect(find.text('No tasks in this room yet.'), findsOneWidget);
});


testWidgets('30 - A user can open and close the avatar picker', (tester) async {
  await _registerAndCreateGroup(tester, 'avatar_picker');
  await _openDrawerPage(tester, 'Account');

  final profileCard = find.byType(Card).first;
  final avatar = find.descendant(
    of: profileCard,
    matching: find.byType(GestureDetector),
  ).first;

  await tester.tap(avatar);
  await tester.pumpAndSettle();

  expect(find.text('Choose avatar'), findsOneWidget);
  expect(find.text('Color'), findsOneWidget);
  expect(find.text('Style'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Choose avatar'), findsNothing);
});


testWidgets('31 - A user can edit an existing cleaning shift', (tester) async {
  await _registerAndCreateGroup(tester, 'schedule_edit_shift');
  await _createRoom(tester, 'Kitchen');
  await _createRoom(tester, 'Bathroom');
  await _openTab(tester, 'Schedule');

  await tester.tap(find.text('Add Shift').first);
  await tester.pumpAndSettle();

  await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Kitchen').last);
  await tester.pumpAndSettle();

  await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
  await tester.pumpAndSettle();

  final currentName = FirebaseAuth.instance.currentUser?.displayName ??
      'schedule_edit_shift Integration Test';

  await tester.tap(find.text(currentName).last);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Save Shift'));
  await tester.pumpAndSettle();

  final moreVert = find.byIcon(Icons.more_vert);
  expect(moreVert, findsOneWidget);

  await tester.tap(moreVert);
  await tester.pumpAndSettle();

  expect(find.text('Edit shifts'), findsOneWidget);

  await tester.tap(find.text('Edit shifts'));
  await tester.pumpAndSettle();

  expect(find.textContaining('Edit shifts —'), findsOneWidget);

  await tester.tap(find.byTooltip('Edit shift'));
  await tester.pumpAndSettle();

  expect(find.textContaining('Edit Shift -'), findsOneWidget);

  await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Bathroom').last);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Update Shift'));
  await tester.pumpAndSettle();

  expect(find.text('Bathroom'), findsWidgets);
});

testWidgets('32 - A user can delete an existing cleaning shift', (tester) async {
  await _registerAndCreateGroup(tester, 'schedule_delete_shift');
  await _createRoom(tester, 'Kitchen');
  await _openTab(tester, 'Schedule');

  await tester.tap(find.text('Add Shift').first);
  await tester.pumpAndSettle();

  await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Kitchen').last);
  await tester.pumpAndSettle();

  await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
  await tester.pumpAndSettle();

  final currentName = FirebaseAuth.instance.currentUser?.displayName ??
      'schedule_delete_shift Integration Test';

  await tester.tap(find.text(currentName).last);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Save Shift'));
  await tester.pumpAndSettle();

    final moreVert = find.byIcon(Icons.more_vert);
  expect(moreVert, findsOneWidget);

  await tester.tap(moreVert);
  await tester.pumpAndSettle();

  expect(find.text('Delete shifts'), findsOneWidget);

  await tester.tap(find.text('Delete shifts'));
  await tester.pumpAndSettle();

  expect(find.textContaining('Delete shifts —'), findsOneWidget);

  await tester.tap(find.byTooltip('Delete shift'));
  await tester.pumpAndSettle();

  expect(find.text('Delete shift?'), findsOneWidget);

  await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
  await tester.pumpAndSettle();

  expect(find.text('No shifts scheduled for this day.'), findsOneWidget);
});




testWidgets('33 - A user can cancel deleting a room', (tester) async {
  await _registerAndCreateGroup(tester, 'room_delete_cancel');
  await _createRoom(tester, 'Kitchen');

  final moreVert = find.byIcon(Icons.more_vert);
  expect(moreVert, findsOneWidget);

  await tester.tap(moreVert);
  await tester.pumpAndSettle();

  expect(find.text('Delete room'), findsOneWidget);

  await tester.tap(find.text('Delete room'));
  await tester.pumpAndSettle();

  expect(find.textContaining('Remove "Kitchen"'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Kitchen'), findsOneWidget);
});

testWidgets('34 - A user can delete an existing room', (tester) async {
  await _registerAndCreateGroup(tester, 'room_delete');
  await _createRoom(tester, 'Kitchen');

  final moreVert = find.byIcon(Icons.more_vert);
  expect(moreVert, findsOneWidget);

  await tester.tap(moreVert);
  await tester.pumpAndSettle();

  expect(find.text('Delete room'), findsOneWidget);

  await tester.tap(find.text('Delete room'));
  await tester.pumpAndSettle();

  expect(find.textContaining('Remove "Kitchen"'), findsOneWidget);

  await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
  await tester.pumpAndSettle();

  expect(find.text('Kitchen'), findsNothing);
});


testWidgets('35 - A user can cancel adding a cleaning task', (tester) async {
  await _registerAndCreateGroup(tester, 'task_add_cancel');
  await _createRoom(tester, 'Kitchen');

  final addTask = find.widgetWithText(TextButton, 'Add Task');
  final tasksList = find.byType(ListView);

  expect(tasksList, findsOneWidget);
  expect(addTask, findsOneWidget);

  await tester.ensureVisible(addTask);
await tester.pumpAndSettle();

expect(addTask.hitTestable(), findsOneWidget);

  await tester.tap(addTask);
  await tester.pumpAndSettle();

  expect(find.text('Add task to Kitchen'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Add task to Kitchen'), findsNothing);
  expect(find.text('Kitchen'), findsOneWidget);
});

testWidgets('36 - A user cannot add an empty cleaning task', (tester) async {
  await _registerAndCreateGroup(tester, 'task_add_empty');
  await _createRoom(tester, 'Kitchen');

  final addTask = find.widgetWithText(TextButton, 'Add Task');
  final tasksList = find.byType(ListView);

  expect(tasksList, findsOneWidget);
  expect(addTask, findsOneWidget);

  await tester.ensureVisible(addTask);
await tester.pumpAndSettle();

expect(addTask.hitTestable(), findsOneWidget);

  await tester.tap(addTask);
  await tester.pumpAndSettle();

  expect(find.text('Add task to Kitchen'), findsOneWidget);

  await tester.tap(find.widgetWithText(FilledButton, 'Add'));
  await tester.pumpAndSettle();

  expect(find.text('Add task to Kitchen'), findsNothing);
  expect(find.text('Kitchen'), findsOneWidget);
});
testWidgets('37 - A user can cancel renaming a room', (tester) async {
  await _registerAndCreateGroup(tester, 'room_rename_cancel');
  await _createRoom(tester, 'Kitchen');

  final roomMenu = find.byIcon(Icons.more_vert);

  expect(roomMenu, findsOneWidget);

  await tester.ensureVisible(roomMenu);
  await tester.pumpAndSettle();

  await tester.tap(roomMenu);
  await tester.pumpAndSettle();

  expect(find.text('Rename room'), findsOneWidget);

  await tester.tap(find.text('Rename room'));
  await tester.pumpAndSettle();

  expect(find.text('New room name'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Kitchen'), findsOneWidget);
  expect(find.text('New room name'), findsNothing);
});

testWidgets('38 - A user can cancel adding a room', (tester) async {
  await _registerAndCreateGroup(tester, 'room_add_cancel');
  await _createRoom(tester, 'Kitchen');

  final addRoom = find.widgetWithText(FilledButton, 'Add Room');

  await tester.ensureVisible(addRoom);
  await tester.tap(addRoom);
  await tester.pumpAndSettle();

  expect(find.text('Enter the name of the new room.'), findsOneWidget);
  expect(find.text('Add Room'), findsOneWidget);

  await tester.pageBack();
  await tester.pumpAndSettle();

  expect(find.text('Enter the name of the new room.'), findsNothing);
  expect(find.text('Kitchen'), findsOneWidget);
});

testWidgets('39 - A user can open and close task management for an empty room', (tester) async {
  await _registerAndCreateGroup(tester, 'empty_room_manage');
  await _createRoom(tester, 'Kitchen');

  final roomMenu = find.byIcon(Icons.more_vert);

  expect(roomMenu, findsOneWidget);

  await tester.ensureVisible(roomMenu);
  await tester.pumpAndSettle();

  await tester.tap(roomMenu);
  await tester.pumpAndSettle();

  expect(find.text('Manage tasks'), findsOneWidget);

  await tester.tap(find.text('Manage tasks'));
  await tester.pumpAndSettle();

  expect(find.text('Kitchen'), findsWidgets);

await tester.binding.handlePopRoute();
await tester.pumpAndSettle();

  expect(find.text('Manage tasks'), findsNothing);
  expect(find.text('Kitchen'), findsOneWidget);
});


testWidgets('40 - A user can cancel editing a household group', (tester) async {
  await _registerAndCreateGroup(tester, 'group_edit_cancel');
  await _openDrawerPage(tester, 'Groups');

  final groupMenu = find.byIcon(Icons.more_vert);

  expect(groupMenu, findsOneWidget);

  await tester.tap(groupMenu);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Edit group'));
  await tester.pumpAndSettle();

  expect(find.text('Edit group'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('group_edit_cancel Integration Group'), findsOneWidget);
  expect(find.text('Jesi'), findsOneWidget);
  expect(find.text('Edit group'), findsNothing);
});

testWidgets('41 - A user can cancel deleting a household group', (tester) async {
  await _registerAndCreateGroup(tester, 'group_delete_cancel');
  await _openDrawerPage(tester, 'Groups');

  final groupMenu = find.byIcon(Icons.more_vert);

  expect(groupMenu, findsOneWidget);

  await tester.tap(groupMenu);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Delete group'));
  await tester.pumpAndSettle();

  expect(find.text('Delete group'), findsOneWidget);
  expect(find.textContaining('Delete "group_delete_cancel Integration Group"?'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('group_delete_cancel Integration Group'), findsOneWidget);
  expect(find.textContaining('Delete "group_delete_cancel Integration Group"?'), findsNothing);
});

testWidgets('42 - A user can cancel adding a shopping product', (tester) async {
  await _registerAndCreateGroup(tester, 'shopping_add_cancel');
  await _openTab(tester, 'To buy');

  await tester.tap(find.text('Add product'));
  await tester.pumpAndSettle();

  expect(find.text('New product'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('New product'), findsNothing);
  expect(find.text('No products to buy.'), findsOneWidget);
});

testWidgets('43 - A user can cancel deleting a shopping product', (tester) async {
  await _registerAndCreateGroup(tester, 'shopping_delete_cancel');
  await _openTab(tester, 'To buy');

  await _addProduct(tester, 'Integration bread', '2');
    await _openPopupMenuFor(tester, 'Integration bread');

  await tester.tap(find.text('Delete'));
  await tester.pumpAndSettle();

  expect(find.text('Delete product?'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Integration bread'), findsOneWidget);
  expect(find.text('Delete product?'), findsNothing);
});

testWidgets('44 - A user can cancel and complete logout from Account', (tester) async {
  await _registerAndCreateGroup(tester, 'account_logout');

  await _openDrawerPage(tester, 'Account');

  final logoutButton = find.text('Log out').last;

  await tester.ensureVisible(logoutButton);
  await tester.tap(logoutButton);
  await tester.pumpAndSettle();

  expect(find.text('Are you sure you want to log out of HouseDuties?'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(FirebaseAuth.instance.currentUser, isNotNull);
  expect(find.text('Log out'), findsOneWidget);

  await tester.ensureVisible(logoutButton);
  await tester.tap(logoutButton);
  await tester.pumpAndSettle();

  await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
  await tester.pumpAndSettle();

  await _waitForCondition(
    tester,
    () => FirebaseAuth.instance.currentUser == null,
  );

  await _waitForText(tester, 'Welcome to HouseDuties!');

  expect(FirebaseAuth.instance.currentUser, isNull);
  expect(find.text('My Account'), findsNothing);
});

testWidgets('45 - A user can complete a household setup journey', (tester) async {
  await _registerAndCreateGroup(tester, 'full_journey');

  await _createRoom(tester, 'Kitchen');

  final addTask = find.widgetWithText(TextButton, 'Add Task');

  expect(addTask, findsOneWidget);

  await tester.ensureVisible(addTask);
  await tester.pumpAndSettle();

  await tester.tap(addTask);
  await tester.pumpAndSettle();

  expect(find.text('Add task to Kitchen'), findsOneWidget);

  await tester.enterText(find.byType(TextField).first, 'Clean the kitchen counter');
  await tester.tap(find.widgetWithText(FilledButton, 'Add'));
  await tester.pumpAndSettle();

  expect(find.text('Clean the kitchen counter'), findsOneWidget);

  await _openTab(tester, 'Schedule');

  await tester.tap(find.text('Add Shift').first);
  await tester.pumpAndSettle();

  expect(find.textContaining('Add Shift -'), findsOneWidget);

  await tester.tap(find.byType(DropdownButtonFormField<String>).at(0));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Kitchen').last);
  await tester.pumpAndSettle();

  await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
  await tester.pumpAndSettle();

  final currentName = FirebaseAuth.instance.currentUser?.displayName ??
      'full_journey Integration Test';

  await tester.tap(find.text(currentName).last);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Save Shift'));
  await tester.pumpAndSettle();

  expect(find.text('Kitchen'), findsWidgets);

  await _openTab(tester, 'To buy');

  await _addProduct(tester, 'Household detergent', '2');

  expect(find.text('Household detergent'), findsOneWidget);
  expect(find.textContaining('Quantity: 2'), findsOneWidget);
});


testWidgets('46 - A user cannot add a shopping product without a name', (tester) async {
  await _registerAndCreateGroup(tester, 'shopping_empty_name');
  await _openTab(tester, 'To buy');

  await tester.tap(find.text('Add product'));
  await tester.pumpAndSettle();

  expect(find.text('New product'), findsOneWidget);

  await tester.tap(find.widgetWithText(FilledButton, 'Add'));
  await tester.pumpAndSettle();

  expect(find.text('New product'), findsNothing);
  expect(find.text('No products to buy.'), findsOneWidget);
});

testWidgets('47 - A user can cancel editing a shopping product', (tester) async {
  await _registerAndCreateGroup(tester, 'shopping_edit_cancel');
  await _openTab(tester, 'To buy');

  await _addProduct(tester, 'Original detergent', '2');
  await _openPopupMenuFor(tester, 'Original detergent');

  await tester.tap(find.text('Edit'));
  await tester.pumpAndSettle();

  expect(find.text('Edit product'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Original detergent'), findsOneWidget);
  expect(find.text('Edit product'), findsNothing);
  expect(find.textContaining('Quantity: 2'), findsOneWidget);
});

testWidgets('48 - A user can cancel editing a shopping purchase', (tester) async {
  await _registerAndCreateGroup(tester, 'shopping_purchase_edit_cancel');
  await _openTab(tester, 'To buy');

  await _addProduct(tester, 'Integration coffee', '1');

  await tester.tap(find.text('Register purchase'));
  await tester.pumpAndSettle();

  await tester.enterText(find.byType(TextField).first, '12.50');
  await tester.tap(find.text('Select all'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Confirm purchase'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('History'));
  await tester.pumpAndSettle();

  expect(find.text('Integration coffee x1'), findsOneWidget);

  await _openPopupMenuFor(tester, 'Integration coffee x1');
  await tester.tap(find.text('Edit purchase'));
  await tester.pumpAndSettle();

  expect(find.text('Edit purchase'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Edit purchase'), findsNothing);
  expect(find.text('Integration coffee x1'), findsOneWidget);
});

testWidgets('49 - A user can cancel undoing a shopping purchase', (tester) async {
  await _registerAndCreateGroup(tester, 'shopping_undo_cancel');
  await _openTab(tester, 'To buy');

  await _addProduct(tester, 'Integration coffee', '1');

  await tester.tap(find.text('Register purchase'));
  await tester.pumpAndSettle();

  await tester.enterText(find.byType(TextField).first, '12.50');
  await tester.tap(find.text('Select all'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('Confirm purchase'));
  await tester.pumpAndSettle();

  await tester.tap(find.text('History'));
  await tester.pumpAndSettle();

  expect(find.text('Integration coffee x1'), findsOneWidget);

  await _openPopupMenuFor(tester, 'Integration coffee x1');
  await tester.tap(find.text('Move back to To buy'));
  await tester.pumpAndSettle();

  expect(find.text('Undo purchase?'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Undo purchase?'), findsNothing);
  expect(find.text('Integration coffee x1'), findsOneWidget);
});

testWidgets('50 - A user cannot confirm a shopping purchase without a price', (tester) async {
  await _registerAndCreateGroup(tester, 'shopping_purchase_no_price');
  await _openTab(tester, 'To buy');

  await _addProduct(tester, 'Integration coffee', '1');

  await tester.tap(find.text('Register purchase'));
  await tester.pumpAndSettle();

  expect(
  find.descendant(
    of: find.byType(AlertDialog),
    matching: find.text('Register purchase'),
  ),
  findsOneWidget,
);

  final confirmButton = find.widgetWithText(
    FilledButton,
    'Confirm purchase',
  );

  expect(confirmButton, findsOneWidget);
  expect(
    tester.widget<FilledButton>(confirmButton).onPressed,
    isNull,
  );

  expect(find.text('Integration coffee'), findsOneWidget);
});


testWidgets('51 - A user can close the absences dialog without saving', (tester) async {
  await _registerAndCreateGroup(tester, 'absences_cancel');

  await _openTab(tester, 'Schedule');
  await tester.pumpAndSettle();

  await tester.tap(find.text('Absences'));
  await tester.pumpAndSettle();

  expect(find.text('Absences & vacations'), findsOneWidget);
  expect(find.text('No upcoming absences.'), findsOneWidget);

  await tester.tap(find.text('Close'));
  await tester.pumpAndSettle();

  expect(find.text('Absences & vacations'), findsNothing);
  expect(find.text('Auto-generate'), findsOneWidget);
});

testWidgets('52 - A user can cancel automatic shift generation', (tester) async {
  await _registerAndCreateGroup(tester, 'cancel_shift_generation');
  await _createRoom(tester, 'Kitchen');

  await _openTab(tester, 'Schedule');
  await tester.pumpAndSettle();

  await tester.tap(find.text('Auto-generate'));
  await tester.pumpAndSettle();

  expect(find.text('Auto-generate shifts'), findsOneWidget);
  expect(find.text('Cleanings per room this week'), findsOneWidget);
  expect(find.text('Kitchen'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Auto-generate shifts'), findsNothing);
  expect(find.text('Auto-generate'), findsOneWidget);
});

testWidgets('53 - A user can cancel changing their password', (tester) async {
  await _registerAndCreateGroup(tester, 'cancel_password_change');

  await _openDrawerPage(tester, 'Account');

  final changePassword = find.text('Change password');
  await tester.ensureVisible(changePassword);
  await tester.tap(changePassword);
  await tester.pumpAndSettle();

  expect(find.text('Change password'), findsNWidgets(2));
  expect(find.text('Current password'), findsOneWidget);
  expect(find.text('New password'), findsOneWidget);
  expect(find.text('Confirm new password'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Current password'), findsNothing);
  expect(FirebaseAuth.instance.currentUser, isNotNull);
  expect(find.text('Log out'), findsOneWidget);
});

testWidgets('54 - A user can cancel permanent account deletion', (tester) async {
  await _registerAndCreateGroup(tester, 'cancel_account_deletion');

  await _openDrawerPage(tester, 'Account');


  final deleteAccount = find.text('Delete account permanently');

  await tester.scrollUntilVisible(
  deleteAccount,
  250,
  scrollable: find.descendant(
    of: find.byType(ListView),
    matching: find.byType(Scrollable),
  ).first,
);

  await tester.tap(deleteAccount);
  await tester.pumpAndSettle();

  expect(find.text('Delete account'), findsOneWidget);
  expect(find.text('This permanently deletes your account and signs you out. This action cannot be undone.'), findsOneWidget);
  expect(find.text('Current password'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Delete account'), findsNothing);
  expect(FirebaseAuth.instance.currentUser, isNotNull);
  expect(find.text('Log out'), findsOneWidget);
});

testWidgets('55 - A user can cancel joining a household group', (tester) async {
  await _registerAndCreateGroup(tester, 'cancel_join_group');

  await _openDrawerPage(tester, 'Groups');

  await tester.tap(find.text('Join with ID'));
  await tester.pumpAndSettle();

  expect(find.text('Join Home Group'), findsOneWidget);
  expect(find.text('Group ID'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('Join Home Group'), findsNothing);
  expect(find.text('My Groups'), findsOneWidget);
});

testWidgets('56 - A user can cancel creating another household group', (tester) async {
  await _registerAndCreateGroup(tester, 'cancel_create_group');

  await _openDrawerPage(tester, 'Groups');

  await tester.tap(find.text('Create group'));
  await tester.pumpAndSettle();

  expect(find.text('New Home Group'), findsOneWidget);
  expect(find.text('Group name'), findsOneWidget);
  expect(find.text('Location'), findsOneWidget);

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('New Home Group'), findsNothing);
  expect(find.text('My Groups'), findsOneWidget);
});

testWidgets('57 - A user can create and switch between household groups', (tester) async {
  await _registerAndCreateGroup(tester, 'switch_groups');

  await _openDrawerPage(tester, 'Groups');

  expect(find.text('switch_groups Integration Group'), findsOneWidget);

  await tester.tap(find.text('Create group'));
  await tester.pumpAndSettle();

  await _fillGroupForm(tester, 'Second Integration Group');
  await tester.tap(find.text('Create & Enter'));
  await tester.pump();

  await _waitForText(tester, 'Second Integration Group');

  expect(find.text('switch_groups Integration Group'), findsOneWidget);

  final firstGroup = find.text('switch_groups Integration Group');
  await tester.ensureVisible(firstGroup);
  await tester.tap(firstGroup);
  await tester.pumpAndSettle();

  final firstGroupCard = find.ancestor(
    of: firstGroup,
    matching: find.byType(Card),
  ).first;

  expect(
    find.descendant(
      of: firstGroupCard,
      matching: find.text('Active'),
    ),
    findsOneWidget,
  );
});

testWidgets('58 - A user can edit an existing household group', (tester) async {
  await _registerAndCreateGroup(tester, 'edit_group');

  await _openDrawerPage(tester, 'Groups');

  await _openPopupMenuFor(tester, 'edit_group Integration Group');
  await tester.tap(find.text('Edit group'));
  await tester.pumpAndSettle();

  expect(find.text('Edit group'), findsOneWidget);

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group name'),
    'Updated Integration Group',
  );

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Location'),
    'Ancona',
  );

  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();

  await _waitForText(tester, 'Updated Integration Group');

  expect(find.text('edit_group Integration Group'), findsNothing);
  expect(find.text('Ancona'), findsOneWidget);
});

testWidgets('59 - A user can cancel deleting a household group', (tester) async {
  await _registerAndCreateGroup(tester, 'cancel_delete_group');

  await _openDrawerPage(tester, 'Groups');

  await _openPopupMenuFor(tester, 'cancel_delete_group Integration Group');
  await tester.tap(find.text('Delete group'));
  await tester.pumpAndSettle();

  expect(find.text('Delete group'), findsOneWidget);
  expect(
    find.textContaining('Delete "cancel_delete_group Integration Group"?'),
    findsOneWidget,
  );

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('cancel_delete_group Integration Group'), findsOneWidget);
  expect(find.text('My Groups'), findsOneWidget);
});

testWidgets('60 - A user can cancel editing a household group', (tester) async {
  await _registerAndCreateGroup(tester, 'cancel_edit_group');

  await _openDrawerPage(tester, 'Groups');

  await _openPopupMenuFor(tester, 'cancel_edit_group Integration Group');
  await tester.tap(find.text('Edit group'));
  await tester.pumpAndSettle();

  expect(find.text('Edit group'), findsOneWidget);

  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group name'),
    'Temporary Group Name',
  );

  await tester.tap(find.text('Cancel'));
  await tester.pumpAndSettle();

  expect(find.text('cancel_edit_group Integration Group'), findsOneWidget);
  expect(find.text('Temporary Group Name'), findsNothing);
});


testWidgets('61 - A user can record a repayment between household members', (tester) async {
  await _registerAndCreateGroup(tester, 'repayment_integration');

  final user = FirebaseAuth.instance.currentUser!;
  final groupRef = await _findIntegrationGroupForUser(
    user.uid,
    'repayment_integration Integration Group',
  );

  final currentMember = GroupMember(
    uid: user.uid,
    name: 'repayment_integration Integration Test',
  );

  const roommate = GroupMember(
    uid: 'local_integration_roommate',
    name: 'Integration Roommate',
    isRegistered: false,
  );

  final purchase = ShoppingPurchase(
    totalCents: 2000,
    paidBy: currentMember,
    splitBetween: [currentMember, roommate],
    purchasedAt: DateTime.now(),
  );

  final item = ShoppingItem(
    id: 'integration_repayment_purchase',
    name: 'Integration groceries',
    quantity: 1,
    isBought: true,
    addedByUid: user.uid,
    addedByName: currentMember.name,
    purchase: purchase,
  );

  await groupRef.update({
    'shoppingList': [item.toJson()],
    'updatedAt': FieldValue.serverTimestamp(),
  });

  await GroupSyncService().registerShoppingRepayment(
    groupId: groupRef.id,
    fromMember: roommate,
    toMember: currentMember,
    amountCents: 500,
    recordedByUid: user.uid,
  );

  final updatedGroup = await groupRef.get();
  final data = updatedGroup.data()!;

  final items = ShoppingGroupData.decodeItems(data['shoppingList']);
  final repayments = ShoppingGroupData.decodeRepayments(
    data['shoppingRepayments'],
  );

  expect(repayments, hasLength(1));
  expect(repayments.single.fromMember.uid, roommate.uid);
  expect(repayments.single.toMember.uid, user.uid);
  expect(repayments.single.amountCents, 500);

  final balances = ShoppingBalanceCalculator.calculate(
    items,
    repayments: repayments,
  );

  expect(balances[user.uid], 500);
  expect(balances[roommate.uid], -500);
});

testWidgets('62 - A user can request a shift exchange and the recipient can decline it', (tester) async {
  final fixture = await _createTwoUserExchangeFixture(
    tester,
    'exchange_decline',
  );

  final slots = await _seedExchangeSchedule(
    groupId: fixture.groupId,
    ownerUid: fixture.ownerUid,
    recipientUid: fixture.recipientUid,
    prefix: 'decline',
  );

  final service = ShiftExchangeService();

  await service.requestExchange(
    fixture.groupId,
    offered: slots.offered,
    requested: slots.requested,
  );

  final groupRef = FirebaseFirestore.instance
      .collection('groups')
      .doc(fixture.groupId);

  final requests = await groupRef
      .collection('shiftExchanges')
      .where('requesterUid', isEqualTo: fixture.ownerUid)
      .get();

  expect(requests.docs, hasLength(1));

  final requestId = requests.docs.single.id;

  final incoming = await service
      .watchIncoming(fixture.groupId, fixture.recipientUid)
      .first;

  final outgoing = await service
      .watchOutgoing(fixture.groupId, fixture.ownerUid)
      .first;

  expect(incoming, hasLength(1));
  expect(incoming.single.id, requestId);
  expect(outgoing, hasLength(1));
  expect(outgoing.single.status, 'pending');

  await FirebaseAuth.instance.signOut();

  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: fixture.recipientEmail,
    password: _testPassword,
  );

  await ShiftExchangeService().respond(
    fixture.groupId,
    requestId,
    accept: false,
  );

  final updatedRequest = await groupRef
      .collection('shiftExchanges')
      .doc(requestId)
      .get();

  expect(updatedRequest.data()?['status'], 'declined');

  await FirebaseAuth.instance.signOut();

  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: fixture.ownerEmail,
    password: _testPassword,
  );
});

testWidgets('63 - A recipient can accept a shift exchange and the shifts are swapped', (tester) async {
  final fixture = await _createTwoUserExchangeFixture(
    tester,
    'exchange_accept',
  );

  final slots = await _seedExchangeSchedule(
    groupId: fixture.groupId,
    ownerUid: fixture.ownerUid,
    recipientUid: fixture.recipientUid,
    prefix: 'accept',
  );

  await ShiftExchangeService().requestExchange(
    fixture.groupId,
    offered: slots.offered,
    requested: slots.requested,
  );

  final groupRef = FirebaseFirestore.instance
      .collection('groups')
      .doc(fixture.groupId);

  final requests = await groupRef
      .collection('shiftExchanges')
      .where('requesterUid', isEqualTo: fixture.ownerUid)
      .get();

  expect(requests.docs, hasLength(1));

  final requestId = requests.docs.single.id;

  await FirebaseAuth.instance.signOut();

  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: fixture.recipientEmail,
    password: _testPassword,
  );

  await ShiftExchangeService().respond(
    fixture.groupId,
    requestId,
    accept: true,
  );

  final updatedRequest = await groupRef
      .collection('shiftExchanges')
      .doc(requestId)
      .get();

  expect(updatedRequest.data()?['status'], 'accepted');

  final updatedGroup = await groupRef.get();
  final schedule = CalendarScheduleData.decode(
    updatedGroup.data()?['calendarSchedule'],
  );

  final offeredShift = schedule[slots.offered.day]![slots.offered.index];
  final requestedShift = schedule[slots.requested.day]![slots.requested.index];

  expect(offeredShift.assignedToUid, fixture.recipientUid);
  expect(requestedShift.assignedToUid, fixture.ownerUid);

  await FirebaseAuth.instance.signOut();

  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: fixture.ownerEmail,
    password: _testPassword,
  );
});



}

String _email(String prefix) =>
    '${prefix}_${DateTime.now().microsecondsSinceEpoch}@houseduties.com';

Future<void> _openRegistration(WidgetTester tester) async {
  if (find.text('Get started').evaluate().isNotEmpty) {
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
  }
  expect(find.text('Welcome to HouseDuties!'), findsOneWidget);
  await tester.tap(find.text("Don't have an account? Register"));
  await tester.pumpAndSettle();
}

Future<void> _fillRegistration(
  WidgetTester tester,
  String email,
  String name,
) async {
  await tester.enterText(find.byType(TextFormField).at(0), name);
  await tester.enterText(find.byType(TextFormField).at(1), email);
  await tester.enterText(find.byType(TextFormField).at(2), _testPassword);
  await tester.enterText(find.byType(TextFormField).at(3), _testPassword);
  await tester.tap(find.text('Create account'));
  await tester.pump();
}

Future<void> _fillGroupForm(WidgetTester tester, String groupName) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Group name'),
    groupName,
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Location'),
    'Jesi',
  );
}

Future<String> _registerAndCreateGroup(
  WidgetTester tester,
  String prefix,
) async {
  await app.main();
  await FirebaseAuth.instance.signOut();
  await tester.pumpAndSettle();
  await _openRegistration(tester);
  final email = _email(prefix);
  await _fillRegistration(tester, email, '$prefix Integration Test');
  await _waitForText(tester, 'Set up your home');
  await tester.tap(find.text('Create group'));
  await tester.pumpAndSettle();
  await _fillGroupForm(tester, '$prefix Integration Group');
  await tester.tap(find.text('Create & Enter'));
  await tester.pump();
  await _waitForText(tester, '$prefix Integration Group');
  return email;
}

Future<void> _waitForText(WidgetTester tester, String value) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(seconds: 1));
    if (find.text(value).evaluate().isNotEmpty) return;
  }
  expect(find.text(value), findsOneWidget);
}

Future<void> _waitForCondition(
  WidgetTester tester,
  bool Function() condition,
) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(seconds: 1));
    if (condition()) return;
  }
  expect(condition(), isTrue);
}

Future<void> _openTab(WidgetTester tester, String label) async {
  final finder = find.text(label);
  expect(finder, findsWidgets);
  await tester.tap(finder.last);
  await tester.pumpAndSettle();
}

Future<void> _openDrawerPage(WidgetTester tester, String label) async {
  await tester.tap(find.byIcon(Icons.menu));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _createRoom(WidgetTester tester, String roomName) async {
  await _openTab(tester, 'Tasks');

  final addRoomTooltip = find.byTooltip('Add room');

  if (addRoomTooltip.evaluate().isNotEmpty) {
    await tester.tap(addRoomTooltip);
  } else {
    await tester.tap(find.widgetWithText(FilledButton, 'Add Room'));
  }

  await tester.pumpAndSettle();

  final roomField = find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        widget.decoration?.labelText == 'Room name',
  );

  expect(roomField, findsOneWidget);

  await tester.enterText(roomField, roomName);
  await tester.tap(find.text('Save Room'));
  await tester.pumpAndSettle();

  await tester.scrollUntilVisible(
    find.text(roomName),
    250,
    scrollable: find.byType(Scrollable).last,
  );

  expect(find.text(roomName), findsOneWidget);
}



Future<void> _addProduct(
  WidgetTester tester,
  String name,
  String quantity,
) async {
  await tester.tap(find.text('Add product'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), name);
  await tester.enterText(find.byType(TextField).at(1), quantity);
  await tester.tap(find.text('Add'));
  await tester.pumpAndSettle();
  expect(find.text(name), findsOneWidget);
}

Future<void> _openPopupMenuFor(
  WidgetTester tester,
  String itemName,
) async {
  final item = find.text(itemName);
  expect(item, findsOneWidget);

  final card = find.ancestor(
    of: item,
    matching: find.byType(Card),
  ).first;

  final menu = find.descendant(
    of: card,
    matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
  );

  expect(menu, findsOneWidget);
  await tester.ensureVisible(menu);
  await tester.tap(menu);
  await tester.pumpAndSettle();
}



Future<DocumentReference<Map<String, dynamic>>> _findIntegrationGroupForUser(
  String uid,
  String groupName,
) async {
  final snapshot = await FirebaseFirestore.instance
      .collection('groups')
      .where('memberUids', arrayContains: uid)
      .get();

  final matches = snapshot.docs
      .where((doc) => doc.data()['name'] == groupName)
      .toList();

  expect(matches, hasLength(1));

  return matches.single.reference;
}

Future<({
  String ownerUid,
  String ownerEmail,
  String recipientUid,
  String recipientEmail,
  String groupId,
})> _createTwoUserExchangeFixture(
  WidgetTester tester,
  String prefix,
) async {
  final ownerEmail = await _registerAndCreateGroup(tester, prefix);

  final ownerUid = FirebaseAuth.instance.currentUser!.uid;

  final groupRef = await _findIntegrationGroupForUser(
    ownerUid,
    '$prefix Integration Group',
  );

  final recipientEmail = _email('${prefix}_recipient');

  final recipientCredential = await FirebaseAuth.instance
      .createUserWithEmailAndPassword(
        email: recipientEmail,
        password: _testPassword,
      );

  final recipientUid = recipientCredential.user!.uid;

  await groupRef.update({
    'memberUids': FieldValue.arrayUnion([recipientUid]),
    'memberNames.$recipientUid': '$prefix Recipient',
    'roommates': FieldValue.arrayUnion(['$prefix Recipient']),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  await FirebaseAuth.instance.signOut();

  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: ownerEmail,
    password: _testPassword,
  );

  return (
    ownerUid: ownerUid,
    ownerEmail: ownerEmail,
    recipientUid: recipientUid,
    recipientEmail: recipientEmail,
    groupId: groupRef.id,
  );
}

Future<({ExchangeSlot offered, ExchangeSlot requested})>
_seedExchangeSchedule({
  required String groupId,
  required String ownerUid,
  required String recipientUid,
  required String prefix,
}) async {
  final today = DateTime.now();

  final offeredDate = DateTime(
    today.year,
    today.month,
    today.day + 7,
  );

  final requestedDate = DateTime(
    today.year,
    today.month,
    today.day + 8,
  );

  final offeredShift = CleaningShift(
    room: 'Kitchen',
    task: '$prefix owner shift',
    assignedTo: 'Integration Owner',
    assignedToUid: ownerUid,
  );

  final requestedShift = CleaningShift(
    room: 'Bathroom',
    task: '$prefix recipient shift',
    assignedTo: 'Integration Recipient',
    assignedToUid: recipientUid,
  );

  final offered = ExchangeSlot(
    day: ScheduleDates.key(offeredDate),
    index: 0,
    shift: offeredShift,
  );

  final requested = ExchangeSlot(
    day: ScheduleDates.key(requestedDate),
    index: 0,
    shift: requestedShift,
  );

  final schedule = <String, List<CleaningShift>>{
    offered.day: [offeredShift],
    requested.day: [requestedShift],
  };

  await FirebaseFirestore.instance
      .collection('groups')
      .doc(groupId)
      .update({
        'calendarSchedule': CalendarScheduleData.encode(schedule),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  return (
    offered: offered,
    requested: requested,
  );
}

