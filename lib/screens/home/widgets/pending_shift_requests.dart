import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../constants/design_tokens.dart';
import '../../../models/shift_exchange.dart';
import '../../../models/group_member.dart';
import '../../../providers/group_members_provider.dart';
import '../../../utils/group_profile_data.dart';
import '../../../providers/shift_exchange_provider.dart';
import '../../../utils/schedule_dates.dart';
import '../../../utils/shift_exchange_logic.dart';

class PendingShiftRequests extends ConsumerWidget {
  final String groupId;
  const PendingShiftRequests({super.key, required this.groupId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(incomingShiftExchangesProvider(groupId));
    final outgoing = ref.watch(outgoingShiftExchangesProvider(groupId));
    final today = DateTime.now();
    final incomingItems = requests.asData?.value ?? const <ShiftExchange>[];
    final sent = outgoing.asData?.value ?? const <ShiftExchange>[];
    final needsSchedule = [...incomingItems, ...sent].any(
      (item) =>
          item.status == 'pending' &&
          ShiftExchangeLogic.isFuture(item.offered.day, today) &&
          ShiftExchangeLogic.isFuture(item.requested.day, today),
    );
    final availability = needsSchedule
        ? ref.watch(exchangeScheduleProvider(groupId))
        : null;
    ExchangeStatus statusFor(ShiftExchange item) =>
        ShiftExchangeLogic.effectiveStatus(
          item,
          availability?.asData?.value,
          today,
        );
    bool open(ShiftExchange item) {
      final status = statusFor(item);
      return status == ExchangeStatus.pending ||
          status == ExchangeStatus.checking;
    }

    final pending = incomingItems.where(open).toList();
    final unavailable = incomingItems
        .where((item) => !open(item))
        .toList()
        .reversed
        .take(3);
    final visibleSent = [
      ...sent.where(open),
      ...sent.where((item) => !open(item)).toList().reversed.take(5),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Pending requests',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        requests.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          ),
          error: (error, stack) => Row(
            children: [
              const Expanded(child: Text('Unable to load exchange requests.')),
              TextButton(
                onPressed: () =>
                    ref.invalidate(incomingShiftExchangesProvider(groupId)),
                child: const Text('Retry'),
              ),
            ],
          ),
          data: (items) => pending.isEmpty
              ? Card(
                  margin: EdgeInsets.zero,
                  elevation: 0,
                  color: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: Theme.of(context).dividerColor),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No pending shift exchanges.'),
                  ),
                )
              : Column(
                  children: [
                    for (final item in pending)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ExchangeRequestCard(
                          key: ValueKey('$groupId/${item.id}'),
                          groupId: groupId,
                          request: item,
                          effectiveStatus: statusFor(item),
                        ),
                      ),
                  ],
                ),
        ),
        if (availability?.hasError == true)
          TextButton(
            onPressed: () => ref.invalidate(exchangeScheduleProvider(groupId)),
            child: const Text('Could not verify shifts. Retry'),
          ),
        if (unavailable.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Unavailable requests',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          for (final item in unavailable)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ExchangeRequestCard(
                key: ValueKey('unavailable-$groupId/${item.id}'),
                groupId: groupId,
                request: item,
                effectiveStatus: statusFor(item),
              ),
            ),
        ],
        if (outgoing.hasError)
          TextButton(
            onPressed: () =>
                ref.invalidate(outgoingShiftExchangesProvider(groupId)),
            child: const Text('Could not load sent requests. Retry'),
          ),
        if (visibleSent.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Sent requests',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          for (final item in visibleSent)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ExchangeRequestCard(
                key: ValueKey('sent-$groupId/${item.id}'),
                groupId: groupId,
                request: item,
                outgoing: true,
                effectiveStatus: statusFor(item),
              ),
            ),
        ],
      ],
    );
  }
}

class _ExchangeRequestCard extends ConsumerStatefulWidget {
  final String groupId;
  final ShiftExchange request;
  final bool outgoing;
  final ExchangeStatus effectiveStatus;

  const _ExchangeRequestCard({
    super.key,
    required this.groupId,
    required this.request,
    required this.effectiveStatus,
    this.outgoing = false,
  });

  @override
  ConsumerState<_ExchangeRequestCard> createState() =>
      _ExchangeRequestCardState();
}

class _ExchangeRequestCardState extends ConsumerState<_ExchangeRequestCard> {
  bool _busy = false;

  Future<void> _respond(bool accept) async {
    if (_busy || widget.effectiveStatus != ExchangeStatus.pending) return;
    setState(() => _busy = true);
    // Keep the messenger; the request card may disappear after the snapshot.
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(shiftExchangeServiceProvider)
          .respond(widget.groupId, widget.request.id, accept: accept);
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              accept ? 'Shift exchange accepted.' : 'Request declined.',
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ShiftExchangeException
                ? error.message
                : 'Could not respond to the request. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _slot(BuildContext context, String title, ExchangeSlot slot) {
    final date = ScheduleDates.fromKey(slot.day);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: theme.brightness == Brightness.dark
              ? colors.surfaceContainerHighest
              : colors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            Text(
              slot.label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              date == null
                  ? slot.day
                  : '${date.day} ${ScheduleDates.months[date.month - 1]}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final members =
        ref.watch(groupMembersProvider)[widget.groupId] ??
        const <GroupMember>[];
    String nameFor(ExchangeSlot slot) => GroupProfileData.displayName(
      slot.shift.assignedToUid,
      slot.shift.assignedTo,
      members,
    );
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.swap_horiz,
                  color: AppColors.warningFor(theme.brightness),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Shift exchange',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              widget.outgoing
                  ? 'Sent to ${nameFor(request.requested)}'
                  : 'Requested by ${nameFor(request.offered)}',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _slot(
                  context,
                  widget.outgoing ? 'You' : nameFor(request.offered),
                  request.offered,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.swap_horiz,
                    color: theme.colorScheme.primary,
                  ),
                ),
                _slot(
                  context,
                  widget.outgoing ? nameFor(request.requested) : 'You',
                  request.requested,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_busy && !widget.outgoing) const LinearProgressIndicator(),
            if (widget.outgoing ||
                widget.effectiveStatus != ExchangeStatus.pending)
              Align(
                alignment: Alignment.centerRight,
                child: Chip(label: Text(widget.effectiveStatus.label)),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _respond(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.onSurface,
                        side: BorderSide(color: theme.colorScheme.outline),
                      ),
                      child: const Text('Decline'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : () => _respond(true),
                      child: const Text('Accept'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
