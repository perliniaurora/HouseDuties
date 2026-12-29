import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';

void main() {
  group('HomeGroup', () {
    const group = HomeGroup(
      id: 'group-1',
      name: 'Casa',
      location: 'Roma',
    );

    test('serializes all fields', () {
      expect(group.toJson(), {
        'id': 'group-1',
        'name': 'Casa',
        'location': 'Roma',
      });
    });

    test('restores all fields from json', () {
      expect(
        HomeGroup.fromJson({
          'id': 'group-1',
          'name': 'Casa',
          'location': 'Roma',
        }),
        group,
      );
    });

    test('uses empty strings for missing json fields', () {
      expect(
        HomeGroup.fromJson({}),
        const HomeGroup(name: '', location: ''),
      );
    });

    test('groups with the same non-empty id are equal', () {
      const first = HomeGroup(
        id: 'same',
        name: 'Casa A',
        location: 'Roma',
      );
      const second = HomeGroup(
        id: 'same',
        name: 'Casa B',
        location: 'Milano',
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('groups without ids compare by name and location', () {
      const first = HomeGroup(name: 'Casa', location: 'Roma');
      const second = HomeGroup(name: 'Casa', location: 'Roma');
      const different = HomeGroup(name: 'Casa', location: 'Milano');

      expect(first, second);
      expect(first.hashCode, second.hashCode);
      expect(first, isNot(different));
    });

    test('different runtime types are not equal', () {
      expect(group == Object(), isFalse);
    });
  });

  group('HomeGroupsState', () {
    const first = HomeGroup(
      id: 'group-1',
      name: 'Casa',
      location: 'Roma',
    );
    const second = HomeGroup(
      id: 'group-2',
      name: 'Appartamento',
      location: 'Milano',
    );

    test('serializes groups and active group id', () {
      const state = HomeGroupsState(
        groups: [first, second],
        activeGroup: second,
      );

      expect(state.toJson(), {
        'groups': [first.toJson(), second.toJson()],
        'activeGroupId': 'group-2',
      });
    });

    test('restores active group by id', () {
      final state = HomeGroupsState.fromJson({
        'groups': [first.toJson(), second.toJson()],
        'activeGroupId': 'group-2',
      });

      expect(state.groups, [first, second]);
      expect(state.activeGroup, second);
      expect(state.syncStatus, GroupSyncStatus.loading);
    });

    test('restores null active group when id is missing', () {
      final state = HomeGroupsState.fromJson({
        'groups': [first.toJson()],
      });

      expect(state.activeGroup, isNull);
      expect(state.groups, [first]);
    });

    test('restores null active group when id is unknown', () {
      final state = HomeGroupsState.fromJson({
        'groups': [first.toJson()],
        'activeGroupId': 'unknown',
      });

      expect(state.activeGroup, isNull);
    });

    test('uses empty groups when json has no groups', () {
      final state = HomeGroupsState.fromJson({});

      expect(state.groups, isEmpty);
      expect(state.activeGroup, isNull);
      expect(state.syncStatus, GroupSyncStatus.loading);
    });

    test('keeps the default ready status in a new state', () {
      const state = HomeGroupsState(
        groups: [],
        activeGroup: null,
      );

      expect(state.syncStatus, GroupSyncStatus.ready);
    });
  });
}
