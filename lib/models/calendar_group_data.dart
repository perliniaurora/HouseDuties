import 'calendar_schedule.dart';
import 'cleaning_shift.dart';
import 'group_member.dart';

/// The calendar, membership and absences at the same document revision.
class CalendarGroupData {
  final DatedShiftsMap shifts;
  final List<GroupMember> members;
  final Map<String, Set<String>> absences;

  CalendarGroupData({
    required DatedShiftsMap shifts,
    required List<GroupMember> members,
    required Map<String, Set<String>> absences,
  }) : shifts = Map<String, List<CleaningShift>>.unmodifiable({
         for (final entry in shifts.entries)
           entry.key: List<CleaningShift>.unmodifiable(entry.value),
       }),
       members = List<GroupMember>.unmodifiable(members),
       absences = Map<String, Set<String>>.unmodifiable({
         for (final entry in absences.entries)
           entry.key: Set<String>.unmodifiable(entry.value),
       });
}
