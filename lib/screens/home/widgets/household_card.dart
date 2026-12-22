import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../constants/design_tokens.dart';
import '../../../models/group_member.dart';
import '../../../providers/account_profile_provider.dart';
import '../../../providers/session_providers.dart';
import '../../../widgets/member_avatar.dart';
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
    final currentUid = ref.watch(currentUserIdProvider);
    final profile = ref.watch(accountProfileProvider);
    GroupMember appearance(GroupMember member) {
      if (member.uid != currentUid || member.avatarCode != null) return member;
      return GroupMember(
        uid: member.uid,
        name: member.name.trim().isEmpty ? profile.name : member.name,
        avatarCode: profile.avatarCode,
        isRegistered: member.isRegistered,
      );
    }

    final memberStream = members == null
        ? ref.watch(groupMembersForGroupProvider(groupId))
        : null;
    final absences = ref.watch(groupAbsencesForGroupProvider(groupId));
    final theme = Theme.of(context);
    final absent = absences.asData?.value[ScheduleDates.key(today)];
    final statusKnown =
        absences.asData != null && !absences.isLoading && !absences.hasError;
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
            ? memberStream?.hasError == true
                  ? TextButton(
                      onPressed: () =>
                          ref.invalidate(groupMembersForGroupProvider(groupId)),
                      child: const Text('Could not load housemates. Retry'),
                    )
                  : const Center(child: LinearProgressIndicator())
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
                                member: appearance(member),
                                isAbsent: absent?.contains(member.uid) ?? false,
                                statusKnown: statusKnown,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  if (absences.hasError)
                    TextButton(
                      onPressed: () => ref.invalidate(
                        groupAbsencesForGroupProvider(groupId),
                      ),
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = member.name.trim();
    final displayName = name.isEmpty ? 'Housemate' : name;
    final linked =
        member.isRegistered &&
        member.uid.trim().isNotEmpty &&
        !member.uid.startsWith('local_') &&
        !member.uid.startsWith('legacy_');
    final label = !linked
        ? 'Not linked'
        : !statusKnown
        ? 'Status unavailable'
        : isAbsent
        ? 'Absent'
        : 'Available';
    final active = linked && statusKnown && !isAbsent;
    final absent = linked && statusKnown && isAbsent;
    final statusColor = active
        ? colors.primary
        : absent
        ? AppColors.warningFor(theme.brightness)
        : colors.onSurfaceVariant;
    return Column(
      children: [
        MemberAvatar(name: displayName, avatarCode: member.avatarCode),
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
          style: TextStyle(color: statusColor, fontSize: 12),
        ),
      ],
    );
  }
}
