import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/shopping_data_provider.dart';
import 'package:house_duties/services/sync_service.dart';

const group = HomeGroup(id: 'group-a', name: 'House', location: 'Milan');

class TestGroups extends HomeGroupsNotifier {
  final HomeGroupsState initialState;

  TestGroups(this.initialState);

  @override
  HomeGroupsState build() => initialState;
}

void main() {
  late FakeFirebaseFirestore firestore;
  late GroupSyncService sync;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    sync = GroupSyncService(db: firestore);
  });

  test('watches shopping items and repayments for a ready group', () async {
    await firestore.collection('groups').doc(group.id).set({
      'shoppingList': [],
      'shoppingRepayments': [],
    });

    final container = ProviderContainer(
      overrides: [
        homeGroupsProvider.overrideWith(
          () => TestGroups(
            const HomeGroupsState(
              groups: [group],
              activeGroup: group,
              syncStatus: GroupSyncStatus.ready,
            ),
          ),
        ),
        syncServiceProvider.overrideWithValue(sync),
      ],
    );
    addTearDown(container.dispose);

    container.listen(
      shoppingDataForGroupProvider(group.id),
      (_, __) {},
      fireImmediately: true,
    );

    final data = await container.read(
      shoppingDataForGroupProvider(group.id).future,
    );

    expect(data.items, isEmpty);
    expect(data.repayments, isEmpty);
  });

  test('does not emit shopping data while groups are loading', () async {
    final container = ProviderContainer(
      overrides: [
        homeGroupsProvider.overrideWith(
          () => TestGroups(
            const HomeGroupsState(
              groups: [group],
              activeGroup: group,
              syncStatus: GroupSyncStatus.loading,
            ),
          ),
        ),
        syncServiceProvider.overrideWithValue(sync),
      ],
    );
    addTearDown(container.dispose);

    final value = container.read(shoppingDataForGroupProvider(group.id));

    expect(value.isLoading, isTrue);
  });

  test('does not emit shopping data for an unknown group', () async {
    final container = ProviderContainer(
      overrides: [
        homeGroupsProvider.overrideWith(
          () => TestGroups(
            const HomeGroupsState(
              groups: [],
              activeGroup: null,
              syncStatus: GroupSyncStatus.ready,
            ),
          ),
        ),
        syncServiceProvider.overrideWithValue(sync),
      ],
    );
    addTearDown(container.dispose);

    final value = container.read(shoppingDataForGroupProvider(group.id));

    expect(value.isLoading, isTrue);
  });

  test('does not emit shopping data for an empty group ID', () async {
    final container = ProviderContainer(
      overrides: [
        homeGroupsProvider.overrideWith(
          () => TestGroups(
            const HomeGroupsState(
              groups: [],
              activeGroup: null,
              syncStatus: GroupSyncStatus.ready,
            ),
          ),
        ),
        syncServiceProvider.overrideWithValue(sync),
      ],
    );
    addTearDown(container.dispose);

    final value = container.read(shoppingDataForGroupProvider(''));

    expect(value.isLoading, isTrue);
  });
}
