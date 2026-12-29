import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/models/shopping_purchase.dart';
import 'package:house_duties/providers/account_profile_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/providers/shopping_data_provider.dart';
import 'package:house_duties/providers/shopping_list_provider.dart';
import 'package:house_duties/services/storage.dart';
import 'package:house_duties/services/sync_service.dart';

const group = HomeGroup(id: 'group-1', name: 'House', location: 'Rome');

class MemoryStorage extends AppStorage {
  final Map<String, dynamic> values;

  MemoryStorage([Map<String, dynamic>? initial])
    : values = Map.of(initial ?? {}),
      super(File('memory'), {});

  @override
  dynamic read(String key) => values[key];

  @override
  Future<void> write(String key, Object value) async {
    values[key] = value;
  }
}

class TestGroups extends HomeGroupsNotifier {
  @override
  HomeGroupsState build() => const HomeGroupsState(
    groups: [group],
    activeGroup: group,
    syncStatus: GroupSyncStatus.ready,
  );
}

void main() {
  late FakeFirebaseFirestore firestore;
  late MemoryStorage storage;
  late ProviderContainer container;

  Future<void> setup({List<Map<String, dynamic>> items = const []}) async {
    firestore = FakeFirebaseFirestore();
    storage = MemoryStorage({
      'accountProfile': {
        'name': 'Profile Name',
        'email': '',
        'avatarCode': null,
      },
    });

    await firestore.collection('groups').doc(group.id).set({
      'memberUids': ['user-1', 'user-2'],
      'memberNames': {'user-1': 'Profile Name', 'user-2': 'Other'},
      'shoppingList': items,
      'shoppingRepayments': [],
    });

    container = ProviderContainer(
      overrides: [
        storageProvider.overrideWithValue(storage),
        syncServiceProvider.overrideWithValue(
          GroupSyncService(
            db: firestore,
            auth: MockFirebaseAuth(
              mockUser: MockUser(uid: 'user-1'),
              signedIn: true,
            ),
          ),
        ),
        homeGroupsProvider.overrideWith(TestGroups.new),
        currentUserIdProvider.overrideWithValue('user-1'),
        currentUserDisplayNameProvider.overrideWithValue('Display Name'),
      ],
    );

    container.listen(shoppingListProvider, (_, __) {});
    await container.read(shoppingDataForGroupProvider(group.id).future);
    container.read(shoppingListProvider);
  }

  tearDown(() {
    container.dispose();
  });

  Future<List<dynamic>> savedItems() async {
    final doc = await firestore.collection('groups').doc(group.id).get();
    return doc.data()!['shoppingList'] as List;
  }

  test('loads items and returns an empty list for an unknown group', () async {
    await setup(items: [const ShoppingItem(name: 'Milk').toJson()]);

    expect(
      container.read(shoppingListProvider.notifier).itemsFor(group),
      hasLength(1),
    );

    expect(
      container
          .read(shoppingListProvider.notifier)
          .itemsFor(
            const HomeGroup(id: 'missing', name: 'Missing', location: ''),
          ),
      isEmpty,
    );
  });

  test('adds a trimmed item and uses profile name as fallback', () async {
    await setup();

    await container
        .read(shoppingListProvider.notifier)
        .addItem(group, '  Bread  ', quantity: 2);

    final items = await savedItems();
    final added = Map<String, dynamic>.from(items.single as Map);

    expect(added['name'], 'Bread');
    expect(added['quantity'], 2);
    expect(added['addedByUid'], 'user-1');
    expect(added['addedByName'], 'Display Name');
  });

  test('normalizes quantity and ignores empty names or group IDs', () async {
    await setup();

    final notifier = container.read(shoppingListProvider.notifier);

    await notifier.addItem(group, 'Eggs', quantity: 0);
    await notifier.addItem(group, '   ');
    await notifier.addItem(
      const HomeGroup(name: 'Invalid', location: ''),
      'Invalid',
    );

    final items = await savedItems();
    expect(items, hasLength(1));
    expect((items.single as Map)['quantity'], 1);
  });

  test('throws when adding to a group whose list is not loaded', () async {
    await setup();

    expect(
      () => container
          .read(shoppingListProvider.notifier)
          .addItem(
            const HomeGroup(id: 'missing', name: 'Missing', location: ''),
            'Bread',
          ),
      throwsStateError,
    );
  });

  test('updates an item and normalizes its quantity', () async {
    await setup(items: [const ShoppingItem(name: 'Milk').toJson()]);

    await container
        .read(shoppingListProvider.notifier)
        .updateItem(group, 0, '  Oat milk ', 0);

    final item = Map<String, dynamic>.from((await savedItems()).single as Map);
    expect(item['name'], 'Oat milk');
    expect(item['quantity'], 1);
  });

  test('ignores invalid update indexes and empty names', () async {
    await setup(items: [const ShoppingItem(name: 'Milk').toJson()]);

    final notifier = container.read(shoppingListProvider.notifier);

    await notifier.updateItem(group, -1, 'Bread', 1);
    await notifier.updateItem(group, 4, 'Bread', 1);
    await notifier.updateItem(group, 0, '  ', 1);

    expect((await savedItems()).single['name'], 'Milk');
  });

  test('renames an item and ignores an invalid index', () async {
    await setup(items: [const ShoppingItem(name: 'Milk').toJson()]);

    final notifier = container.read(shoppingListProvider.notifier);

    await notifier.renameItem(group, 0, 'Cheese');
    await notifier.renameItem(group, 8, 'Invalid');

    expect((await savedItems()).single['name'], 'Cheese');
  });

  test('removes an item and ignores an invalid index', () async {
    await setup(
      items: [
        const ShoppingItem(name: 'Milk').toJson(),
        const ShoppingItem(name: 'Bread').toJson(),
      ],
    );

    final notifier = container.read(shoppingListProvider.notifier);

    await notifier.removeItem(group, 8);
    await notifier.removeItem(group, 0);

    expect((await savedItems()).single['name'], 'Bread');
  });

  test('cannot remove an already purchased item', () async {
  final purchase = ShoppingPurchase(
    totalCents: 500,
    paidBy: GroupMember(uid: 'user-1', name: 'User'),
    splitBetween: [
      GroupMember(uid: 'user-1', name: 'User'),
    ],
    purchasedAt: DateTime.utc(2026, 12, 26),
  );

  await setup(
    items: [
      ShoppingItem(
        name: 'Milk',
        isBought: true,
        purchase: purchase,
      ).toJson(),
    ],
  );

  final notifier = container.read(shoppingListProvider.notifier);

  await expectLater(
    notifier.removeItem(group, 0),
    throwsA(isA<StateError>()),
  );
});

  test('registers a purchase and can undo it', () async {
    await setup(items: [const ShoppingItem(name: 'Milk').toJson()]);

    const member = GroupMember(uid: 'user-1', name: 'Profile Name');
    final purchase = ShoppingPurchase(
      totalCents: 500,
      paidBy: member,
      splitBetween: const [member],
      purchasedAt: DateTime.utc(2026, 12, 20),
    );

    final notifier = container.read(shoppingListProvider.notifier);
    var expected = notifier.itemsFor(group);

    await notifier.registerPurchase(
      group,
      0,
      purchase,
      expectedItems: expected,
    );

    var item = ShoppingItem.fromJson(
      Map<String, dynamic>.from((await savedItems()).single as Map),
    );
    expect(item.isBought, isTrue);
    expect(item.purchase!.totalCents, 500);

    expected = [item];
    await notifier.undoPurchase(group, 0, expectedItems: expected);

    item = ShoppingItem.fromJson(
      Map<String, dynamic>.from((await savedItems()).single as Map),
    );
    expect(item.isBought, isFalse);
    expect(item.purchase, isNull);
  });

  test('rejects invalid purchase operations', () async {
    await setup(items: [const ShoppingItem(name: 'Milk').toJson()]);

    final notifier = container.read(shoppingListProvider.notifier);
    final purchase = ShoppingPurchase(
      totalCents: 500,
      paidBy: const GroupMember(uid: 'user-1', name: 'User'),
      splitBetween: const [GroupMember(uid: 'user-1', name: 'User')],
      purchasedAt: DateTime.utc(2026, 12, 20),
    );

    final expected = notifier.itemsFor(group);

    await expectLater(
      notifier.registerPurchase(group, 4, purchase, expectedItems: expected),
      throwsStateError,
    );

    await expectLater(
      notifier.updatePurchase(group, 0, purchase, expectedItems: expected),
      throwsStateError,
    );

    await expectLater(
      notifier.undoPurchase(group, 0, expectedItems: expected),
      throwsStateError,
    );
  });
}
