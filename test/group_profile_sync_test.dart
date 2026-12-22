import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/avatar_choice.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/group_members_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/utils/group_profile_data.dart';
import 'package:house_duties/widgets/member_avatar.dart';

const first = HomeGroup(id: 'a', name: 'First', location: 'Parma');
const second = HomeGroup(id: 'b', name: 'Second', location: 'Milano');

class TestGroups extends HomeGroupsNotifier {
  @override
  HomeGroupsState build() =>
      const HomeGroupsState(groups: [first, second], activeGroup: first);
}

void main() {
  test('Existing group receives a shared avatar and renamed member', () {
    final old = <String, dynamic>{
      'memberUids': ['b', 'a'],
      'memberNames': {'b': 'Bianca', 'a': 'Aurora'},
      'roommates': ['Bianca', 'Aurora', 'Legacy'],
      'calendarSchedule': {'2026-12-24': []},
    };
    final change = GroupProfileData.profileUpdate(
      old,
      uid: 'b',
      name: 'Bianca Maria',
      avatarCode: 'avatar:plum:pet',
    );
    final updated = {...old, ...change};
    expect(updated['memberNames'], {'b': 'Bianca Maria', 'a': 'Aurora'});
    expect(updated['memberAvatars'], {'b': 'avatar:plum:pet'});
    expect(updated['roommates'], ['Aurora', 'Legacy', 'Bianca Maria']);
    expect(
      identical(old['calendarSchedule'], updated['calendarSchedule']),
      isTrue,
    );
    final members = GroupProfileData.members(updated);
    expect(
      members.where((m) => m.uid == 'b').single.avatarCode,
      'avatar:plum:pet',
    );
    expect(members.any((m) => m.name == 'Bianca'), isFalse);
    expect(
      GroupProfileData.profileUpdate(
        updated,
        uid: 'b',
        name: 'Bianca Maria',
        avatarCode: 'avatar:plum:pet',
      ),
      isEmpty,
    );
  });

  test('Do not overwrite another member avatar or remove a shared name', () {
    final data = <String, dynamic>{
      'memberUids': ['a', 'b'],
      'memberNames': {'a': 'Bianca', 'b': 'Bianca'},
      'roommates': ['Bianca'],
      'memberAvatars': {'a': 'avatar:ochre:sun'},
    };
    final changes = GroupProfileData.profileUpdate(
      data,
      uid: 'b',
      name: 'Bianca Maria',
      avatarCode: 'avatar:plum:pet',
    );
    expect(changes['memberAvatars'], {
      'a': 'avatar:ochre:sun',
      'b': 'avatar:plum:pet',
    });
    expect(changes['roommates'], ['Bianca', 'Bianca Maria']);
    expect(
      GroupProfileData.profileUpdate(
        data,
        uid: 'not-a-member',
        name: 'Other',
        avatarCode: null,
      ),
      isEmpty,
    );
  });

  test('Avatar codes are sanitized and history serialization is unchanged', () {
    expect(
      AvatarChoice.parse('avatar:invalid:unknown').code,
      'avatar:sage:initials',
    );
    expect(AvatarChoice.parse(null).code, 'avatar:sage:initials');
    expect(AvatarChoice.initials('Bianca Maria'), 'BM');
    const member = GroupMember(
      uid: 'b',
      name: 'Bianca',
      avatarCode: 'avatar:plum:pet',
    );
    expect(member.toJson(), {'uid': 'b', 'name': 'Bianca'});
  });

  test('Live labels use UID and never rewrite the saved shift or revision', () {
    const shift = CleaningShift(
      room: 'Kitchen',
      assignedTo: 'Bianca',
      assignedToUid: 'b',
      exchangeRevision: 'revision',
    );
    const members = [GroupMember(uid: 'b', name: 'Bianca Maria')];
    final label = GroupProfileData.displayName(
      shift.assignedToUid,
      shift.assignedTo,
      members,
    );
    expect(label, 'Bianca Maria');
    expect(shift.assignedTo, 'Bianca');
    expect(shift.exchangeRevision, 'revision');
    expect(
      GroupProfileData.displayName('', 'Legacy name', members),
      'Legacy name',
    );
  });

  test('All group memberships load, and switching keeps both groups', () async {
    final container = ProviderContainer(
      overrides: [
        homeGroupsProvider.overrideWith(TestGroups.new),
        groupMembersForGroupProvider('a').overrideWith(
          (ref) => Stream.value(const [GroupMember(uid: 'a', name: 'Aurora')]),
        ),
        groupMembersForGroupProvider('b').overrideWith(
          (ref) => Stream.value(const [GroupMember(uid: 'b', name: 'Bianca')]),
        ),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(groupMembersProvider, (_, _) {});
    addTearDown(sub.close);
    await container.read(groupMembersForGroupProvider('a').future);
    await container.read(groupMembersForGroupProvider('b').future);
    expect(
      container.read(groupMembersProvider).keys,
      unorderedEquals(['a', 'b']),
    );
    container.read(homeGroupsProvider.notifier).selectGroup(second);
    expect(container.read(groupMembersProvider)['a']!.single.name, 'Aurora');
    expect(container.read(groupMembersProvider)['b']!.single.name, 'Bianca');
  });

  for (final brightness in Brightness.values) {
    testWidgets('Custom avatar renders and changes in $brightness', (
      tester,
    ) async {
      Future<void> render(String code) => tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Scaffold(
            body: MemberAvatar(name: 'Bianca Maria', avatarCode: code),
          ),
        ),
      );
      await render('avatar:plum:pet');
      expect(find.byIcon(Icons.pets_outlined), findsOneWidget);
      expect(
        tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundColor,
        const Color(0xFF8C6D8A),
      );
      await render('avatar:ochre:initials');
      expect(find.byIcon(Icons.pets_outlined), findsNothing);
      expect(find.text('BM'), findsOneWidget);
      expect(
        tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundColor,
        const Color(0xFFC99B4E),
      );
    });
  }
}
