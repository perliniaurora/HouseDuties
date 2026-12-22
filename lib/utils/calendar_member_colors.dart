import 'package:flutter/material.dart';

import '../models/cleaning_shift.dart';
import '../models/group_member.dart';
import 'absence_shift_adjustment.dart';
import 'shift_generator.dart';

/// These are assignment colours, deliberately independent of profile avatars.
class CalendarMemberColors {
  CalendarMemberColors._();

  static const _light = [
    Color(0xFF39796A), // sage
    Color(0xFFB36B35), // ochre
    Color(0xFF8A5681), // plum
    Color(0xFF456B98), // slate blue
    Color(0xFFB65353), // terracotta
    Color(0xFF63762E), // olive
    Color(0xFF397F91), // ocean
    Color(0xFF875F38), // cocoa
    Color(0xFF795CB0), // violet
    Color(0xFFAF4F79), // rose
  ];
  static const _dark = [
    Color(0xFF92C8B7),
    Color(0xFFEEB07D),
    Color(0xFFD8A3CF),
    Color(0xFFA6C2EC),
    Color(0xFFF1A19B),
    Color(0xFFC2D48A),
    Color(0xFF8BD0DF),
    Color(0xFFD0AE88),
    Color(0xFFC0A9F1),
    Color(0xFFF0A3CB),
  ];

  static int _stableHash(String uid) {
    // Don't use String.hashCode: its stability between runtimes is unspecified.
    var hash = 0;
    for (final unit in uid.codeUnits) {
      hash = (31 * hash + unit) & 0x7fffffff;
    }
    return hash;
  }

  /// Allocate from the entire membership, never just today's available people.
  /// Sorted UIDs and deterministic probing give every normal-sized household
  /// distinct colours on every device, independent of order/name/absence.
  static Map<String, Color> forMembers(
    Iterable<GroupMember> members,
    Brightness brightness,
  ) {
    final palette = brightness == Brightness.dark ? _dark : _light;
    final result = <String, Color>{};
    final usedSlots = <int>{};
    final usedColors = <Color>{...palette};

    var extra = 0;
    for (final member in ShiftGenerator.realRoommates(members)) {
      if (usedSlots.length < palette.length) {
        var index = _stableHash(member.uid) % palette.length;
        while (!usedSlots.add(index)) {
          index = (index + 1) % palette.length;
        }
        result[member.uid] = palette[index];
      } else {
        // Large households get additional hues rather than duplicate slots.
        Color color;
        do {
          color = HSLColor.fromAHSL(
            1,
            (extra++ * 137.508) % 360,
            0.60,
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
