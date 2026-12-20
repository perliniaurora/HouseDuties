import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../models/group_member.dart';
import '../../../providers/group_absences_provider.dart';
import '../../../utils/schedule_dates.dart';

class SelectedDayAbsencesCard extends ConsumerWidget {
  const SelectedDayAbsencesCard({
    super.key,
    required this.selectedDate,
    required this.members,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  final DateTime selectedDate;
  final List<GroupMember> members;
  final EdgeInsetsGeometry margin;

  static List<String> _resolveLabelsForDate(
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

    final labels = <String>[];
    for (final rawUid in absentUids) {
      final uid = rawUid.trim();
      if (uid.isEmpty) continue;
      final name = nameByUid[uid];
      labels.add((name != null && name.isNotEmpty) ? name : uid);
    }

    labels.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return labels;
  }

  static String _formatSentence(DateTime date, List<String> names) {
    final formattedDate = DateFormat('d MMMM', 'it_IT').format(date);
    if (names.length == 1) {
      return 'Il $formattedDate è assente ${names.first}';
    }
    final last = names.last;
    final head = names.sublist(0, names.length - 1).join(', ');
    return 'Il $formattedDate sono assenti $head e $last';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final absencesAsync = ref.watch(groupAbsencesProvider);
    final absencesByDate =
        absencesAsync.asData?.value ?? const <String, Set<String>>{};

    final dateKey = ScheduleDates.key(selectedDate);
    final labels = _resolveLabelsForDate(dateKey, absencesByDate, members);

    if (labels.isEmpty) {
      return const SizedBox.shrink();
    }

    final sentence = _formatSentence(selectedDate, labels);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      width: double.infinity,
      margin: margin,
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
              sentence,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}