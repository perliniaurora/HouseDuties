import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/house_activity.dart';
import 'package:house_duties/providers/house_activity_provider.dart';
import 'package:house_duties/screens/home/widgets/house_activity_card.dart';

import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shopping_group_data.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/models/shopping_repayment.dart';
import 'package:house_duties/providers/shopping_data_provider.dart';

const _groupId = 'group-1';
final _now = DateTime(2026, 12, 27, 15);

final _alice = GroupMember(uid: 'alice', name: 'Alice');
final _bob = GroupMember(uid: 'bob', name: 'Bob');

ShoppingGroupData _shoppingData({required bool settled}) {
  final purchase = ShoppingPurchase(
    totalCents: 1000,
    paidBy: _alice,
    splitBetween: [_alice, _bob],
    purchasedAt: _now,
  );

  return ShoppingGroupData(
    items: [
      ShoppingItem(
        id: 'item-1',
        name: 'Groceries',
        isBought: true,
        purchase: purchase,
      ),
    ],
    repayments: settled
        ? [
            ShoppingRepayment(
              id: 'repayment-1',
              fromMember: _bob,
              toMember: _alice,
              amountCents: 500,
              recordedAt: _now,
              recordedByUid: _bob.uid,
            ),
          ]
        : [],
  );
}

HouseActivity _activity({
  String name = 'Alice',
  String detail = 'Kitchen',
  HouseActivityType type = HouseActivityType.cleaningCompleted,
  DateTime? date,
  List<String> effectiveDates = const [],
}) {
  return HouseActivity(
    actorUid: 'user-1',
    actorName: name,
    type: type,
    detail: detail,
    createdAt: date ?? _now,
    effectiveDates: effectiveDates,
  );
}

Widget _testApp({
  required Stream<List<HouseActivity>> stream,
  ShoppingGroupData? shoppingData,
}) {
  return ProviderScope(
    overrides: [
      houseActivityProvider(_groupId).overrideWith((ref) => stream),
      shoppingDataForGroupProvider(_groupId).overrideWith(
        (ref) => Stream.value(shoppingData ?? _shoppingData(settled: false)),
      ),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: HouseActivityCard(groupId: _groupId, now: _now),
      ),
    ),
  );
}

void main() {
  group('HouseActivityCard', () {
    testWidgets('shows a loading indicator while activities load', (
      tester,
    ) async {
      final completer = Completer<List<HouseActivity>>();

      await tester.pumpWidget(
        _testApp(stream: Stream.fromFuture(completer.future)),
      );
      await tester.pump();

      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('shows an empty message when there are no activities', (
      tester,
    ) async {
      await tester.pumpWidget(
        _testApp(stream: Stream.value(<HouseActivity>[])),
      );
      await tester.pumpAndSettle();

      expect(find.text('No recent activity yet.'), findsOneWidget);
    });

    testWidgets('shows activity titles, details, icons and date labels', (
      tester,
    ) async {
      final activities = [
        _activity(
          name: 'Alice',
          detail: 'Kitchen',
          type: HouseActivityType.cleaningCompleted,
          date: DateTime(2026, 12, 27, 14),
        ),
        _activity(
          name: 'Bob',
          detail: 'Groceries',
          type: HouseActivityType.purchaseRegistered,
          date: DateTime(2026, 12, 26, 10),
        ),
        _activity(
          name: 'Charlie',
          detail: 'Electricity bill',
          type: HouseActivityType.repaymentRecorded,
          date: DateTime(2026, 12, 25, 9),
        ),
        _activity(
          name: 'Dana',
          detail: '',
          type: HouseActivityType.absenceAdded,
          date: DateTime(2026, 12, 27, 8),
        ),
      ];

      await tester.pumpWidget(_testApp(stream: Stream.value(activities)));
      await tester.pumpAndSettle();

      expect(find.text('Alice completed a cleaning shift'), findsOneWidget);
      expect(find.text('Bob registered a purchase'), findsOneWidget);
      expect(find.text('Charlie recorded a repayment'), findsOneWidget);
      expect(find.text('Dana added an absence'), findsOneWidget);

      expect(find.text('Kitchen'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('Electricity bill'), findsOneWidget);

      expect(find.text('Today, 14:00'), findsOneWidget);
      expect(find.text('Yesterday, 10:00'), findsOneWidget);
      expect(find.text('25 Dec 2026, 09:00'), findsOneWidget);

      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      expect(find.byIcon(Icons.shopping_cart_outlined), findsOneWidget);
      expect(find.byIcon(Icons.payments_outlined), findsOneWidget);
      expect(find.byIcon(Icons.event_busy_outlined), findsOneWidget);
    });

    testWidgets('uses a fallback name when the actor name is empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _testApp(
          stream: Stream.value([_activity(name: '   ', detail: 'Living room')]),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('A housemate completed a cleaning shift'),
        findsOneWidget,
      );
    });

    testWidgets('expands to show all activities and can collapse again', (
      tester,
    ) async {
      final activities = List.generate(
        7,
        (index) =>
            _activity(name: 'Person $index', detail: 'Task $index', date: _now),
      );

      await tester.pumpWidget(_testApp(stream: Stream.value(activities)));
      await tester.pumpAndSettle();

      expect(find.text('Person 0 completed a cleaning shift'), findsOneWidget);
      expect(find.text('Person 4 completed a cleaning shift'), findsOneWidget);
      expect(find.text('Person 5 completed a cleaning shift'), findsNothing);
      expect(find.text('Show more'), findsOneWidget);

      await tester.tap(find.text('Show more'));
      await tester.pumpAndSettle();

      expect(find.text('Person 5 completed a cleaning shift'), findsOneWidget);
      expect(find.text('Person 6 completed a cleaning shift'), findsOneWidget);
      expect(find.text('Show less'), findsOneWidget);

      await tester.tap(find.text('Show less'));
      await tester.pumpAndSettle();

      expect(find.text('Person 5 completed a cleaning shift'), findsNothing);
      expect(find.text('Show more'), findsOneWidget);
    });

    testWidgets('shows an error and allows retry', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            houseActivityProvider(_groupId).overrideWithValue(
              AsyncError<List<HouseActivity>>(
                Exception('Test error'),
                StackTrace.current,
              ),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: HouseActivityCard(groupId: _groupId, now: _now),
            ),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Could not load house activity.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
    });
  });

  testWidgets('shows cleaning completions only for the current week', (
    tester,
  ) async {
    final activities = [
      _activity(name: 'Previous', detail: 'Kitchen · 2026-12-20'),
      _activity(name: 'Current', detail: 'Bathroom · 2026-12-26'),
      _activity(name: 'Next', detail: 'Living room · 2026-12-28'),
      _activity(name: 'Legacy', detail: 'Kitchen'),
    ];

    await tester.pumpWidget(_testApp(stream: Stream.value(activities)));
    await tester.pumpAndSettle();

    expect(find.text('Previous completed a cleaning shift'), findsNothing);
    expect(find.text('Current completed a cleaning shift'), findsOneWidget);
    expect(find.text('Next completed a cleaning shift'), findsNothing);
    expect(find.text('Legacy completed a cleaning shift'), findsOneWidget);
  });

  testWidgets(
    'shows absences when at least one effective date is in the current week',
    (tester) async {
      final activities = [
        _activity(
          name: 'Previous',
          type: HouseActivityType.absenceAdded,
          effectiveDates: ['2026-12-20'],
        ),
        _activity(
          name: 'Current',
          type: HouseActivityType.absenceAdded,
          effectiveDates: ['2026-12-24'],
        ),
        _activity(
          name: 'Mixed',
          type: HouseActivityType.absenceAdded,
          effectiveDates: ['2026-12-20', '2026-12-25'],
        ),
        _activity(
          name: 'Next',
          type: HouseActivityType.absenceAdded,
          effectiveDates: ['2026-12-28'],
        ),
        _activity(name: 'Legacy', type: HouseActivityType.absenceAdded),
      ];

      await tester.pumpWidget(_testApp(stream: Stream.value(activities)));
      await tester.pumpAndSettle();

      expect(find.text('Previous added an absence'), findsNothing);
      expect(find.text('Current added an absence'), findsOneWidget);
      expect(find.text('Mixed added an absence'), findsOneWidget);
      expect(find.text('Next added an absence'), findsNothing);
      expect(find.text('Legacy added an absence'), findsOneWidget);
    },
  );

  testWidgets('keeps purchases visible while group balances are outstanding', (
    tester,
  ) async {
    await tester.pumpWidget(
      _testApp(
        stream: Stream.value([
          _activity(
            name: 'Alice',
            detail: 'Groceries',
            type: HouseActivityType.purchaseRegistered,
          ),
        ]),
        shoppingData: _shoppingData(settled: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alice registered a purchase'), findsOneWidget);
  });

  testWidgets('hides purchases when all group balances are settled', (
    tester,
  ) async {
    await tester.pumpWidget(
      _testApp(
        stream: Stream.value([
          _activity(
            name: 'Alice',
            detail: 'Groceries',
            type: HouseActivityType.purchaseRegistered,
          ),
        ]),
        shoppingData: _shoppingData(settled: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alice registered a purchase'), findsNothing);
    expect(find.text('No recent activity yet.'), findsOneWidget);
  });
}
