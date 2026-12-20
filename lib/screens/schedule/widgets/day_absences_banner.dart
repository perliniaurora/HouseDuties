import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../models/group_member.dart';
import '../../../utils/schedule_dates.dart';

class DayAbsencesBanner extends StatelessWidget {
  const DayAbsencesBanner({
    super.key,
    required this.date,
    required this.absencesByDate,
    required this.members,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  final DateTime date;
  final Map<String, Set<String>> absencesByDate;
  final List<GroupMember> members;
  final EdgeInsetsGeometry padding;

  static List<String> resolveNamesForDate(
    String dateKey,
    Map<String, Set<String>> absencesByDate,
    List<GroupMember> members,
  ) {
    final absentUids = absencesByDate[dateKey];
    if (absentUids == null || absentUids.isEmpty) {
      return const <String>[];
    }

    final nameByUid = <String, String>{
      for (final member in members) member.uid.trim(): member.name.trim(),
    };

    final names = <String>[
      for (final uid in absentUids)
        if ((nameByUid[uid.trim()] ?? '').isNotEmpty) nameByUid[uid.trim()]!,
    ]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return names;
  }

  static String formatSentence(DateTime date, List<String> names) {
    if (names.isEmpty) return '';
    final formattedDate = DateFormat('d MMMM', 'it_IT').format(date);
    if (names.length == 1) {
      return 'Il $formattedDate è assente ${names.first}';
    }
    final last = names.last;
    final head = names.sublist(0, names.length - 1).join(', ');
    return 'Il $formattedDate sono assenti $head e $last';
  }

  @override
  Widget build(BuildContext context) {
    final dateKey = ScheduleDates.key(date);
    final names = resolveNamesForDate(dateKey, absencesByDate, members);
    if (names.isEmpty) {
      return const SizedBox.shrink();
    }

    final message = formatSentence(date, names);
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: padding,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.secondaryContainer.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: scheme.secondary.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.event_busy_outlined,
              size: 18,
              color: scheme.onSecondaryContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}