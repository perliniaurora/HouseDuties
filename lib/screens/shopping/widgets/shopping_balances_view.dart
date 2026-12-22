import 'package:flutter/material.dart';

import '../../../widgets/adaptive_layout.dart';

import '../../../constants/design_tokens.dart';
import '../../../models/group_member.dart';
import '../../../models/shopping_item.dart';
import '../../../models/shopping_repayment.dart';
import '../../../utils/shopping_balance_calculator.dart';
import '../../../utils/shopping_money.dart';
import 'shopping_repayment_history.dart';

class ShoppingBalancesView extends StatelessWidget {
  final List<ShoppingItem> items;
  final List<GroupMember> members;
  final List<ShoppingRepayment> repayments;
  final String currentUserUid;
  final bool busy;

  final void Function(
    GroupMember fromMember,
    GroupMember toMember,
    int maxCents,
  )
  onRecordRepayment;

  const ShoppingBalancesView({
    super.key,
    required this.items,
    required this.members,
    required this.repayments,
    required this.currentUserUid,
    required this.busy,
    required this.onRecordRepayment,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final successColor = theme.brightness == Brightness.dark
        ? AppColors.darkSuccess
        : AppColors.success;

    final balances = ShoppingBalanceCalculator.calculate(
      items,
      repayments: repayments,
    );

    final knownMembers = <String, GroupMember>{};

    for (final item in items) {
      final purchase = item.purchase;

      if (purchase == null) continue;

      knownMembers[purchase.paidBy.uid] = purchase.paidBy;

      for (final member in purchase.splitBetween) {
        knownMembers[member.uid] = member;
      }
    }

    for (final repayment in repayments) {
      knownMembers[repayment.fromMember.uid] = repayment.fromMember;
      knownMembers[repayment.toMember.uid] = repayment.toMember;
    }

    for (final member in members) {
      knownMembers[member.uid] = member;
      balances.putIfAbsent(member.uid, () => 0);
    }

    final personalBalance = balances[currentUserUid] ?? 0;

    final transfers = ShoppingBalanceCalculator.suggestedTransfers(balances);

    Color balanceColor(int cents) {
      if (cents > 0) return successColor;
      if (cents < 0) return scheme.error;
      return scheme.onSurfaceVariant;
    }

    String signedAmount(int cents) {
      return '${cents > 0 ? '+' : ''}${ShoppingMoney.format(cents)}';
    }

    GroupMember memberFor(String uid) {
      return knownMembers[uid] ?? GroupMember(uid: uid, name: 'Unknown member');
    }

    String nameFor(String uid) {
      return memberFor(uid).displayName;
    }

    final legacyCount = items
        .where((item) => item.isBought && item.purchase == null)
        .length;

    final memberIds = balances.keys.toList()
      ..sort((first, second) => nameFor(first).compareTo(nameFor(second)));

    return ListView(
      primary: false,
      padding: const EdgeInsets.all(20),
      children: [
        AdaptivePanes(
          first: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: personalBalance > 0
                      ? AppColors.successContainerFor(theme.brightness)
                      : personalBalance < 0
                      ? scheme.errorContainer
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Your balance'),
                    const SizedBox(height: 8),
                    Text(
                      signedAmount(personalBalance),
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: balanceColor(personalBalance),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      personalBalance > 0
                          ? 'You are owed money'
                          : personalBalance < 0
                          ? 'You owe money'
                          : 'You are settled up',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text('Group balances', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final uid in memberIds)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.account_circle_outlined),
                  title: Text(
                    uid == currentUserUid
                        ? '${nameFor(uid)} (You)'
                        : nameFor(uid),
                  ),
                  trailing: Text(
                    signedAmount(balances[uid]!),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: balanceColor(balances[uid]!),
                    ),
                  ),
                ),
            ],
          ),
          second: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Suggested repayments', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              if (transfers.isEmpty)
                const Text('All balances are settled.')
              else
                for (final transfer in transfers)
                  Card(
                    color: theme.cardColor,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: theme.dividerColor),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${nameFor(transfer.fromUid)} owes '
                                  '${nameFor(transfer.toUid)}',
                                ),
                              ),
                              Text(
                                ShoppingMoney.format(transfer.cents),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          if (transfer.fromUid == currentUserUid ||
                              transfer.toUid == currentUserUid)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: busy
                                    ? null
                                    : () => onRecordRepayment(
                                        memberFor(transfer.fromUid),
                                        memberFor(transfer.toUid),
                                        transfer.cents,
                                      ),
                                icon: const Icon(Icons.check_circle_outline),
                                label: const Text('Record repayment'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              if (legacyCount > 0) ...[
                const SizedBox(height: 20),
                Text(
                  '$legacyCount older purchases have no cost information '
                  'and are not included in the balances.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
              const Divider(height: 40),
              ShoppingRepaymentHistory(repayments: repayments),
            ],
          ),
        ),
      ],
    );
  }
}
