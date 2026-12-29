import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/group_absences_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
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

  test('returns an empty map when there is no active group', () async {
    final container = ProviderContainer(
      overrides: [
        homeGroupsProvider.overrideWith(
          () =>
              TestGroups(const HomeGroupsState(groups: [], activeGroup: null)),
        ),
        syncServiceProvider.overrideWithValue(sync),
      ],
    );
    addTearDown(container.dispose);

    final result = Completer<GroupAbsencesMap>();

    final subscription = container.listen(groupAbsencesProvider, (_, next) {
      next.whenData((value) {
        if (!result.isCompleted) result.complete(value);
      });
    }, fireImmediately: true);
    addTearDown(subscription.close);

    expect(await result.future, isEmpty);
  });

  test('watches absences for the active group', () async {
    await firestore.collection('groups').doc(group.id).set({'absences': {}});

    final container = ProviderContainer(
      overrides: [
        homeGroupsProvider.overrideWith(
          () => TestGroups(
            const HomeGroupsState(groups: [group], activeGroup: group),
          ),
        ),
        syncServiceProvider.overrideWithValue(sync),
      ],
    );
    addTearDown(container.dispose);

    final result = Completer<GroupAbsencesMap>();

    final subscription = container.listen(groupAbsencesProvider, (_, next) {
      next.whenData((value) {
        if (!result.isCompleted) result.complete(value);
      });
    }, fireImmediately: true);
    addTearDown(subscription.close);

    expect(await result.future, isEmpty);
  });

  test('group-keyed provider watches the requested group', () async {
    await firestore.collection('groups').doc(group.id).set({'absences': {}});

    final container = ProviderContainer(
      overrides: [syncServiceProvider.overrideWithValue(sync)],
    );
    addTearDown(container.dispose);

    final result = Completer<GroupAbsencesMap>();

    final subscription = container.listen(
      groupAbsencesForGroupProvider(group.id),
      (_, next) {
        next.whenData((value) {
          if (!result.isCompleted) result.complete(value);
        });
      },
      fireImmediately: true,
    );
    addTearDown(subscription.close);

    expect(await result.future, isEmpty);
  });

  test(
    'group-keyed provider returns an empty map for an empty group ID',
    () async {
      final container = ProviderContainer(
        overrides: [syncServiceProvider.overrideWithValue(sync)],
      );
      addTearDown(container.dispose);

      final result = Completer<GroupAbsencesMap>();

      final subscription = container.listen(groupAbsencesForGroupProvider(''), (
        _,
        next,
      ) {
        next.whenData((value) {
          if (!result.isCompleted) result.complete(value);
        });
      }, fireImmediately: true);
      addTearDown(subscription.close);

      expect(await result.future, isEmpty);
    },
  );
}
