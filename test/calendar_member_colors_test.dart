import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/calendar_group_data.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/utils/calendar_member_colors.dart';

const a = GroupMember(uid: 'a', name: 'Aurora');
const b = GroupMember(uid: 'b', name: 'Bianca');
const c = GroupMember(uid: 'c', name: 'Alessia');
const first = CleaningShift(
  room: 'Kitchen',
  assignedTo: 'Aurora',
  assignedToUid: 'a',
);
const second = CleaningShift(
  room: 'Bathroom',
  assignedTo: 'Bianca',
  assignedToUid: 'b',
);
const neutral = Color(0xFF626962);
const members = [a, b, c];

void main() {
  test(
    'Colours are deterministic, distinct and independent of avatar/name',
    () {
      for (final brightness in Brightness.values) {
        final original = CalendarMemberColors.forMembers(members, brightness);
        expect(original.values.toSet().length, 3);
        expect(
          CalendarMemberColors.forMembers([
            c,
            b,
            const GroupMember(
              uid: 'a',
              name: 'New name',
              avatarCode: 'avatar:plum:pet',
            ),
            const GroupMember(
              uid: 'legacy_Manual',
              name: 'Manual',
              isRegistered: false,
            ),
          ], brightness),
          original,
        );
      }
    },
  );

  test('Hash collisions and larger households have distinct colours', () {
    // All single character digits in the same modulo bucket, plus further IDs.
    final largeGroup = [
      for (var index = 0; index < 15; index++)
        GroupMember(uid: 'user${index * 10}', name: 'Member $index'),
    ];
    for (final brightness in Brightness.values) {
      final colors = CalendarMemberColors.forMembers(largeGroup, brightness);
      expect(colors.length, 15);
      expect(colors.values.toSet().length, 15);
      expect(
        CalendarMemberColors.forMembers(largeGroup.reversed, brightness),
        colors,
      );
    }
  });

  test('Multiple assignments share a marker, but the count is retained', () {
    final colors = CalendarMemberColors.forMembers(members, Brightness.light);
    final markers = CalendarMemberColors.markersForDay(
      shifts: [
        first,
        second,
        first.copyWith(room: 'Balcony'),
      ],
      members: members,
      colors: colors,
      absent: {},
      neutral: neutral,
    );
    expect(markers.map((marker) => marker.id), ['member:a', 'member:b']);
    expect(markers.first.color, colors['a']);
    expect(markers.first.description, 'Aurora: 2 shifts');
  });

  test('An absent member does not get a coloured unfinished assignment', () {
    final colors = CalendarMemberColors.forMembers(members, Brightness.dark);
    final markers = CalendarMemberColors.markersForDay(
      shifts: [
        first.copyWith(assignedTo: 'Bianca', assignedToUid: 'b'),
        second,
      ],
      members: members,
      colors: colors,
      absent: {'a'},
      neutral: neutral,
    );
    expect(markers.single.id, 'member:b');
    expect(markers.single.color, colors['b']);
    final stale = CalendarMemberColors.markerForShift(
      shift: first,
      members: members,
      colors: colors,
      absent: {'a'},
      neutral: neutral,
    );
    expect(stale.id, 'unavailable');
    expect(stale.color, neutral);
  });

  test(
    'Completed history remains coloured; unassigned shifts stay neutral',
    () {
      final colors = CalendarMemberColors.forMembers(members, Brightness.light);
      final markers = CalendarMemberColors.markersForDay(
        shifts: [
          first.copyWith(isCompleted: true),
          second.copyWith(assignedTo: '', assignedToUid: ''),
        ],
        members: members,
        colors: colors,
        absent: {'a', 'b', 'c'},
        neutral: neutral,
      );
      expect(markers.first.color, colors['a']);
      expect(markers.last.id, 'unassigned');
      expect(markers.last.color, neutral);
    },
  );

  test('Legacy names resolve only when unambiguous', () {
    final colors = CalendarMemberColors.forMembers(members, Brightness.light);
    CalendarDayMarker marker(List<GroupMember> available) =>
        CalendarMemberColors.markerForShift(
          shift: first.copyWith(assignedToUid: ''),
          members: available,
          colors: colors,
          absent: {},
          neutral: neutral,
        );
    expect(marker(members).id, 'member:a');
    expect(
      marker([a, const GroupMember(uid: 'd', name: 'Aurora')]).id,
      'unknown',
    );
  });

  test('CalendarGroupData freezes all three inputs of one snapshot', () {
    final shifts = <String, List<CleaningShift>>{
      '2027-01-05': [first],
    };
    final absences = <String, Set<String>>{
      '2027-01-05': {'b'},
    };
    final snapshot = CalendarGroupData(
      shifts: shifts,
      members: members,
      absences: absences,
    );
    shifts.values.single.clear();
    absences.values.single.clear();
    expect(snapshot.shifts.values.single, [first]);
    expect(snapshot.absences.values.single, {'b'});
    expect(() => snapshot.shifts.values.single.clear(), throwsUnsupportedError);
  });
}
