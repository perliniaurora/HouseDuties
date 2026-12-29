import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/group_member.dart';

void main() {
  group('GroupMember', () {
    group('displayName', () {
      test('returns the name when it is not empty', () {
        const member = GroupMember(uid: 'user-1', name: 'Alessia');

        expect(member.displayName, 'Alessia');
      });

      test('trims whitespace around the name', () {
        const member = GroupMember(uid: 'user-1', name: '  Alessia  ');

        expect(member.displayName, 'Alessia');
      });

      test('uses the uid when the name is empty', () {
        const member = GroupMember(uid: 'user-1', name: '');

        expect(member.displayName, 'Member (user-1)');
      });

      test('uses the uid when the name contains only whitespace', () {
        const member = GroupMember(uid: 'user-1', name: '   ');

        expect(member.displayName, 'Member (user-1)');
      });
    });

    group('JSON serialization', () {
      test('toJson serializes uid and name only', () {
        const member = GroupMember(
          uid: 'user-1',
          name: 'Alessia',
          avatarCode: 'avatar:plum:pet',
          isRegistered: false,
        );

        expect(member.toJson(), {
          'uid': 'user-1',
          'name': 'Alessia',
        });
      });

      test('fromJson restores uid and name', () {
        final member = GroupMember.fromJson({
          'uid': 'user-1',
          'name': 'Alessia',
        });

        expect(member.uid, 'user-1');
        expect(member.name, 'Alessia');
        expect(member.avatarCode, isNull);
        expect(member.isRegistered, isTrue);
      });

      test('fromJson uses defaults for missing fields', () {
        final member = GroupMember.fromJson({});

        expect(member.uid, '');
        expect(member.name, '');
      });

      test('fromJson uses defaults for null fields', () {
        final member = GroupMember.fromJson({
          'uid': null,
          'name': null,
        });

        expect(member.uid, '');
        expect(member.name, '');
      });
    });

    group('equality', () {
      test('an object is equal to itself', () {
        const member = GroupMember(uid: 'user-1', name: 'Alessia');

        expect(member == member, isTrue);
      });

      test('members with the same fields are equal', () {
        const first = GroupMember(
          uid: 'user-1',
          name: 'Alessia',
          avatarCode: 'avatar:plum:pet',
          isRegistered: false,
        );
        const second = GroupMember(
          uid: 'user-1',
          name: 'Alessia',
          avatarCode: 'avatar:plum:pet',
          isRegistered: false,
        );

        expect(first, second);
        expect(first.hashCode, second.hashCode);
      });

      test('members with different uids are not equal', () {
        const first = GroupMember(uid: 'user-1', name: 'Alessia');
        const second = GroupMember(uid: 'user-2', name: 'Alessia');

        expect(first, isNot(second));
      });

      test('members with different names are not equal', () {
        const first = GroupMember(uid: 'user-1', name: 'Alessia');
        const second = GroupMember(uid: 'user-1', name: 'Bianca');

        expect(first, isNot(second));
      });

      test('members with different avatar codes are not equal', () {
        const first = GroupMember(
          uid: 'user-1',
          name: 'Alessia',
          avatarCode: 'avatar:plum:pet',
        );
        const second = GroupMember(
          uid: 'user-1',
          name: 'Alessia',
          avatarCode: 'avatar:blue:pet',
        );

        expect(first, isNot(second));
      });

      test('members with different registration states are not equal', () {
        const first = GroupMember(uid: 'user-1', name: 'Alessia');
        const second = GroupMember(
          uid: 'user-1',
          name: 'Alessia',
          isRegistered: false,
        );

        expect(first, isNot(second));
      });

      test('a member is not equal to an object of another type', () {
        const member = GroupMember(uid: 'user-1', name: 'Alessia');

        expect(member == 'user-1', isFalse);
      });
    });
  });
}
