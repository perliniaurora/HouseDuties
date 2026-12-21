import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/group_member.dart';
import '../../../providers/group_absences_provider.dart';
import '../../../providers/group_members_provider.dart';
import '../../../utils/schedule_dates.dart';

class HouseholdCard extends ConsumerWidget {
  final String groupId;
  final DateTime today;

  const HouseholdCard({super.key, required this.groupId, required this.today});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(groupMembersProvider)[groupId];
    final absences = ref.watch(groupAbsencesProvider);
    final theme = Theme.of(context);
    final absent = absences.asData?.value[ScheduleDates.key(today)];
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: members == null
            ? const Center(child: LinearProgressIndicator())
            : members.isEmpty
            ? const Text('No housemates yet.')
            : Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth < 220 ? 2 : 3;
                      const gap = 8.0;
                      final width =
                          (constraints.maxWidth - gap * (columns - 1)) /
                          columns;
                      return Wrap(
                        spacing: gap,
                        runSpacing: 14,
                        children: [
                          for (final member in members)
                            SizedBox(
                              width: width,
                              child: _Housemate(
                                member: member,
                                isAbsent: absent?.contains(member.uid) ?? false,
                                statusKnown: absences.asData != null,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  if (absences.hasError)
                    TextButton(
                      onPressed: () => ref.invalidate(groupAbsencesProvider),
                      child: const Text('Could not load absences. Retry'),
                    ),
                ],
              ),
      ),
    );
  }
}

class _Housemate extends StatelessWidget {
  final GroupMember member;
  final bool isAbsent;
  final bool statusKnown;

  const _Housemate({
    required this.member,
    required this.isAbsent,
    required this.statusKnown,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name = member.name.trim();
    final displayName = name.isEmpty ? 'Housemate' : name;
    final linked =
        !member.uid.startsWith('local_') && !member.uid.startsWith('legacy_');
    final label = !linked
        ? 'Not linked'
        : !statusKnown
        ? 'Status unavailable'
        : isAbsent
        ? 'Absent'
        : 'Available';
    final active = linked && statusKnown && !isAbsent;
    return Column(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: active
              ? colors.primary.withValues(alpha: 0.13)
              : colors.surfaceContainerHighest,
          foregroundColor: active ? colors.primary : colors.onSurfaceVariant,
          child: Text(
            String.fromCharCode(displayName.runes.first).toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          displayName,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
        ),
      ],
    );
  }
}
