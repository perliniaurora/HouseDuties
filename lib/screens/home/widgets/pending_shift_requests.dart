import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/shift_exchange.dart';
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
    final today = ScheduleDates.key(DateTime.now());
    final sent = (outgoing.asData?.value ?? const <ShiftExchange>[])
        .where(
          (item) =>
              item.offered.day.compareTo(today) >= 0 ||
              item.requested.day.compareTo(today) >= 0,
        )
        .toList();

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
          data: (items) => items.isEmpty
              ? Text(
                  'No pending shift exchanges.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                )
              : Column(
                  children: [
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ExchangeRequestCard(
                          key: ValueKey('$groupId/${item.id}'),
                          groupId: groupId,
                          request: item,
                        ),
                      ),
                  ],
                ),
        ),
        if (sent.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(
            'Sent requests',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          for (final item in sent)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${item.offered.label} ↔ ${item.requested.label}'),
              subtitle: Text('To ${item.requested.shift.assignedTo}'),
              trailing: Text(
                item.status == 'accepted'
                    ? 'Accepted'
                    : item.status == 'declined'
                    ? 'Declined'
                    : 'Pending',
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

  const _ExchangeRequestCard({
    super.key,
    required this.groupId,
    required this.request,
  });

  @override
  ConsumerState<_ExchangeRequestCard> createState() =>
      _ExchangeRequestCardState();
}

class _ExchangeRequestCardState extends ConsumerState<_ExchangeRequestCard> {
  bool _busy = false;

  Future<void> _respond(bool accept) async {
    if (_busy) return;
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
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(slot.label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(date == null ? slot.day : ScheduleDates.dayLabel(date)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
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
            const Row(
              children: [
                Icon(Icons.swap_horiz),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Shift exchange',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Requested by ${request.offered.shift.assignedTo}'),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _slot(context, 'Their shift', request.offered),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.swap_horiz),
                ),
                _slot(context, 'Your shift', request.requested),
              ],
            ),
            const SizedBox(height: 16),
            if (_busy) const LinearProgressIndicator(),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _busy ? null : () => _respond(false),
                  child: const Text('Decline'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : () => _respond(true),
                  child: const Text('Accept'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
