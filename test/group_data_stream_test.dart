import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_task.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/models/shopping_group_data.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/providers/cleaning_tasks_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/shopping_data_provider.dart';
import 'package:house_duties/providers/shopping_list_provider.dart';
import 'package:house_duties/providers/shopping_repayments_provider.dart';

const first = HomeGroup(id: 'a', name: 'A', location: 'Parma');
const second = HomeGroup(id: 'b', name: 'B', location: 'Milano');

class TestGroups extends HomeGroupsNotifier {
  @override
  HomeGroupsState build() =>
      const HomeGroupsState(groups: [first, second], activeGroup: first);
}

void main() {
  testWidgets('Derived providers share each group stream and switch cleanly', (
    tester,
  ) async {
    final subscriptions = <String, int>{};

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeGroupsProvider.overrideWith(TestGroups.new),
          for (final group in [first, second]) ...[
            shoppingDataForGroupProvider(group.id).overrideWith((ref) {
              subscriptions.update(
                group.id,
                (value) => value + 1,
                ifAbsent: () => 1,
              );
              return Stream.value(
                ShoppingGroupData(
                  items: [
                    ShoppingItem(id: group.id, name: 'Product ${group.id}'),
                  ],
                  repayments: [],
                ),
              );
            }),
            cleaningTasksForGroupProvider(group.id).overrideWith(
              (ref) => Stream.value(<String, List<CleaningTask>>{
                'Room ${group.id}': [],
              }),
            ),
          ],
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              final group = ref.watch(homeGroupsProvider).activeGroup!;
              final items = ref.watch(shoppingListProvider)[group];
              final repayments = ref.watch(
                shoppingRepaymentsProvider,
              )[group.id];
              final rooms = ref.watch(cleaningTasksProvider)[group];
              final shared = ref.watch(shoppingDataForGroupProvider(group.id));
              return Column(
                children: [
                  if (items != null) Text(items.single.name),
                  if (rooms != null) Text(rooms.keys.single),
                  if (repayments?.asData != null && shared.asData != null)
                    const Text('Ready'),
                  TextButton(
                    onPressed: () => ref
                        .read(homeGroupsProvider.notifier)
                        .selectGroup(second),
                    child: const Text('Switch'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Product a'), findsOneWidget);
    expect(find.text('Room a'), findsOneWidget);
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Product b'), findsNothing);

    await tester.tap(find.text('Switch'));
    await tester.pumpAndSettle();
    expect(find.text('Product b'), findsOneWidget);
    expect(find.text('Room b'), findsOneWidget);
    expect(find.text('Product a'), findsNothing);
    expect(find.text('Room a'), findsNothing);
    expect(subscriptions, {'a': 1, 'b': 1});
    expect(tester.takeException(), isNull);
  });
}
