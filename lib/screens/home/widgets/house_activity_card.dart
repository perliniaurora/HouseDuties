import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../constants/design_tokens.dart';
import '../../../models/house_activity.dart';
import '../../../providers/house_activity_provider.dart';
import '../../../providers/shopping_data_provider.dart';
import '../../../utils/schedule_dates.dart';
import '../../../utils/shopping_balance_calculator.dart';

class HouseActivityCard extends ConsumerStatefulWidget {
  final String groupId;
  final DateTime now;

  const HouseActivityCard({
    super.key,
    required this.groupId,
    required this.now,
  });

  @override
  ConsumerState<HouseActivityCard> createState() => _HouseActivityCardState();
}

class _HouseActivityCardState extends ConsumerState<HouseActivityCard> {
  bool _expanded = false;

  bool _isInCurrentWeek(String dateKey, DateTime weekStart) {
    final date = ScheduleDates.fromKey(dateKey);
    if (date == null) return true;

    final nextWeek = ScheduleDates.addDays(weekStart, 7);

    return !date.isBefore(weekStart) && date.isBefore(nextWeek);
  }

  bool _isVisible(
    HouseActivity activity,
    DateTime weekStart,
    bool hasOutstandingBalances,
  ) {
    switch (activity.type) {
      case HouseActivityType.absenceAdded:
        // Keep legacy events that do not contain effective dates.
        if (activity.effectiveDates.isEmpty) return true;

        return activity.effectiveDates.any(
          (dateKey) => _isInCurrentWeek(dateKey, weekStart),
        );

      case HouseActivityType.cleaningCompleted:
        // Keep legacy events without a date in their detail.
        final separator = activity.detail.lastIndexOf(' · ');
        if (separator < 0) return true;

        final dateKey = activity.detail.substring(separator + 3).trim();
        return _isInCurrentWeek(dateKey, weekStart);

      case HouseActivityType.purchaseRegistered:
        return hasOutstandingBalances;

      case HouseActivityType.repaymentRecorded:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activity = ref.watch(houseActivityProvider(widget.groupId));
    final shopping = ref.watch(shoppingDataForGroupProvider(widget.groupId));
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: activity.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(16),
          child: LinearProgressIndicator(),
        ),
        error: (_, _) => Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Expanded(child: Text('Could not load house activity.')),
              TextButton(
                onPressed: () =>
                    ref.invalidate(houseActivityProvider(widget.groupId)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No recent activity yet.'),
            );
          }

          final weekStart = ScheduleDates.startOfWeek(widget.now);

          // If financial data is not available yet, keep purchase events
          // visible rather than hiding them prematurely.
          final shoppingData = shopping.asData?.value;
          final hasOutstandingBalances = shoppingData == null
              ? true
              : ShoppingBalanceCalculator.calculate(
                  shoppingData.items,
                  repayments: shoppingData.repayments,
                ).values.any((balance) => balance != 0);

          final filtered = items
              .where(
                (item) => _isVisible(item, weekStart, hasOutstandingBalances),
              )
              .toList();

          if (filtered.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No recent activity yet.'),
            );
          }

          final visible = _expanded ? filtered : filtered.take(5).toList();

          return Column(
            children: [
              for (var index = 0; index < visible.length; index++) ...[
                if (index > 0)
                  const Divider(height: 1, indent: 12, endIndent: 12),
                _ActivityRow(activity: visible[index], now: widget.now),
              ],
              if (filtered.length > 5)
                TextButton(
                  onPressed: () {
                    setState(() => _expanded = !_expanded);
                  },
                  child: Text(_expanded ? 'Show less' : 'Show more'),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  final HouseActivity activity;
  final DateTime now;

  const _ActivityRow({required this.activity, required this.now});

  String _timeLabel() {
    final date = activity.createdAt.toLocal();
    final time = DateFormat('HH:mm', 'en_US').format(date);

    if (ScheduleDates.sameDay(date, now)) {
      return 'Today, $time';
    }

    if (ScheduleDates.sameDay(date, ScheduleDates.addDays(now, -1))) {
      return 'Yesterday, $time';
    }

    return '${DateFormat('d MMM yyyy', 'en_US').format(date)}, $time';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final icon = switch (activity.type) {
      HouseActivityType.cleaningCompleted => Icons.check_circle_outline,
      HouseActivityType.purchaseRegistered => Icons.shopping_cart_outlined,
      HouseActivityType.repaymentRecorded => Icons.payments_outlined,
      HouseActivityType.absenceAdded => Icons.event_busy_outlined,
    };

    return ListTile(
      leading: Icon(
        icon,
        color: activity.type == HouseActivityType.cleaningCompleted
            ? AppColors.successFor(theme.brightness)
            : AppColors.warningFor(theme.brightness),
        size: 22,
      ),
      title: Text(activity.title, style: const TextStyle(fontSize: 14)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (activity.detail.isNotEmpty)
            Text(activity.detail, style: const TextStyle(fontSize: 13)),
          Text(
            _timeLabel(),
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
