import 'package:flutter/material.dart';

import '../models/cleaning_shift.dart';
import '../models/group_member.dart';
import 'absence_shift_adjustment.dart';
import 'shift_generator.dart';

/// These are assignment colours, deliberately independent of profile avatars.
class CalendarMemberColors {
  CalendarMemberColors._();

  static const _light = [
    Color(0xFF3568A8),
    Color(0xFFC46522),
    Color(0xFF32845D),
    Color(0xFF8051B5),
    Color(0xFFC44350),
    Color(0xFF997500),
    Color(0xFF168397),
    Color(0xFFB43880),
    Color(0xFF805637),
    Color(0xFF647C29),
  ];

  static const _dark = [
    Color(0xFF82B5FF),
    Color(0xFFFFAD66),
    Color(0xFF72D6A0),
    Color(0xFFC49AFF),
    Color(0xFFFF858F),
    Color(0xFFF5D466),
    Color(0xFF62D4E5),
    Color(0xFFF493CC),
    Color(0xFFCDA783),
    Color(0xFFB6D66E),
  ];

  /// Assign contrasting colours in deterministic UID order.
  /// Availability, display names and avatars do not affect colours.
  static Map<String, Color> forMembers(
    Iterable<GroupMember> members,
    Brightness brightness,
  ) {
    final palette = brightness == Brightness.dark ? _dark : _light;

    final roommates = ShiftGenerator.realRoommates(members).toList()
      ..sort((a, b) => a.uid.compareTo(b.uid));

    final result = <String, Color>{};
    final usedColors = <Color>{...palette};

    var extra = 0;

    for (final member in roommates) {
      final index = result.length;

      if (index < palette.length) {
        result[member.uid] = palette[index];
      } else {
        Color color;

        do {
          color = HSLColor.fromAHSL(
            1,
            (extra++ * 137.508) % 360,
            0.65,
            brightness == Brightness.dark ? 0.72 : 0.42,
          ).toColor();
        } while (!usedColors.add(color));

        result[member.uid] = color;
      }
    }

    return result;
  }

  static CalendarDayMarker markerForShift({
    required CleaningShift shift,
    required List<GroupMember> members,
    required Map<String, Color> colors,
    required Set<String> absent,
    required Color neutral,
  }) {
    if (shift.isUnassigned) {
      return CalendarDayMarker('unassigned', 'Unassigned', neutral);
    }
    final uid = AbsenceShiftAdjustment.ownerOf(shift, members);
    final color = colors[uid];
    if (uid == null || color == null) {
      return CalendarDayMarker('unknown', 'Unknown or former member', neutral);
    }
    if (!shift.isCompleted && absent.contains(uid)) {
      // Never hide unfinished work if a legacy assignment is invalid.
      return CalendarDayMarker(
        'unavailable',
        'Assignment unavailable',
        neutral,
      );
    }
    final member = members.firstWhere((member) => member.uid.trim() == uid);
    return CalendarDayMarker('member:$uid', member.displayName, color);
  }

  /// One dot per assignee/day, even when that person has multiple shifts.
  /// The accessible description includes the number of shifts.
  static List<CalendarDayMarker> markersForDay({
    required Iterable<CleaningShift> shifts,
    required List<GroupMember> members,
    required Map<String, Color> colors,
    required Set<String> absent,
    required Color neutral,
  }) {
    final result = <String, CalendarDayMarker>{};
    for (final shift in shifts) {
      final marker = markerForShift(
        shift: shift,
        members: members,
        colors: colors,
        absent: absent,
        neutral: neutral,
      );
      final previous = result[marker.id];
      result[marker.id] = CalendarDayMarker(
        marker.id,
        marker.label,
        marker.color,
        count: (previous?.count ?? 0) + 1,
      );
    }
    return result.values.toList()..sort((a, b) => a.id.compareTo(b.id));
  }
}

class CalendarDayMarker {
  final String id;
  final String label;
  final Color color;
  final int count;

  const CalendarDayMarker(this.id, this.label, this.color, {this.count = 1});

  String get description => '$label: $count ${count == 1 ? 'shift' : 'shifts'}';
}
