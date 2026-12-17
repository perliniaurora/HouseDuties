import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shopping_purchase.dart';
import '../../providers.dart';
import 'dialogs/shopping_purchase_dialog.dart';
import 'dialogs/shopping_repayment_dialog.dart';
import 'widgets/shopping_pending_list.dart';
import 'widgets/shopping_history_list.dart';
import 'widgets/shopping_balances_view.dart';

part 'dialogs/shopping_item_dialog.dart';

typedef _ShoppingItemFormData = ({String name, int quantity});

class ShoppingListPage extends ConsumerStatefulWidget {
  const ShoppingListPage({super.key});

  @override
  ConsumerState<ShoppingListPage> createState() => _ShoppingListPageState();
}

class _ShoppingListPageState extends ConsumerState<ShoppingListPage> {
  bool _busy = false;

  bool _isActive(HomeGroup group) {
    return mounted && ref.read(homeGroupsProvider).activeGroup?.id == group.id;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save(Future<void> Function() action) async {
    if (_busy || !mounted) return;

    setState(() => _busy = true);

    try {
      await action();
    } catch (error) {
      _showMessage(
        error is StateError
            ? error.message.toString()
            : 'Unable to save. Check your connection and try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _addItem(HomeGroup group) async {
    final result = await showDialog<_ShoppingItemFormData>(
      context: context,
      builder: (context) => const _ShoppingItemDialog(
        dialogTitle: 'New product',
        confirmLabel: 'Add',
        initialName: '',
        initialQuantity: 1,
      ),
    );

    if (!_isActive(group) || result == null) return;

    await _save(
      () => ref
          .read(shoppingListProvider.notifier)
          .addItem(group, result.name, quantity: result.quantity),
    );
  }

  Future<void> _editItem(
    HomeGroup group,
    List<ShoppingItem> items,
    int index,
  ) async {
    final item = items[index];

    final result = await showDialog<_ShoppingItemFormData>(
      context: context,
      builder: (context) => _ShoppingItemDialog(
        dialogTitle: 'Edit product',
        confirmLabel: 'Save',
        initialName: item.name,
        initialQuantity: item.quantity,
      ),
    );

    if (!_isActive(group) || result == null) return;

    await _save(
      () => ref
          .read(shoppingListProvider.notifier)
          .updateItem(
            group,
            index,
            result.name,
            result.quantity,
            expectedItems: items,
          ),
    );
  }

  Future<void> _deleteItem(
    HomeGroup group,
    List<ShoppingItem> items,
    int index,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text('Remove ${items[index].name} from the shopping list?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (!_isActive(group) || confirmed != true) return;

    await _save(
      () => ref
          .read(shoppingListProvider.notifier)
          .removeItem(group, index, expectedItems: items),
    );
  }

  Future<void> _buyItem(
    HomeGroup group,
    List<ShoppingItem> items,
    List<GroupMember> members,
    int index,
  ) async {
    final currentUid = ref.read(currentUserIdProvider);
    final item = items[index];

    final availableMembers = <String, GroupMember>{
      for (final member in members)
        if (member.uid.isNotEmpty && !member.uid.startsWith('legacy_'))
          member.uid: member,
    };

    if (!availableMembers.containsKey(currentUid)) {
      _showMessage('Group members are not ready. Please try again.');
      return;
    }

    final previousPurchase = item.purchase;

    if (previousPurchase != null) {
      availableMembers.putIfAbsent(
        previousPurchase.paidBy.uid,
        () => previousPurchase.paidBy,
      );

      for (final member in previousPurchase.splitBetween) {
        availableMembers.putIfAbsent(member.uid, () => member);
      }
    }

    final purchase = await showDialog<ShoppingPurchase>(
      context: context,
      builder: (context) => ShoppingPurchaseDialog(
        item: item,
        members: availableMembers.values.toList(),
        currentUserUid: currentUid,
      ),
    );

    if (!_isActive(group) || purchase == null) return;

    await _save(() {
      final notifier = ref.read(shoppingListProvider.notifier);

      if (item.isBought) {
        return notifier.updatePurchase(
          group,
          index,
          purchase,
          expectedItems: items,
        );
      }

      return notifier.registerPurchase(
        group,
        index,
        purchase,
        expectedItems: items,
      );
    });
  }

  Future<void> _undoPurchase(
    HomeGroup group,
    List<ShoppingItem> items,
    int index,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Undo purchase?'),
        content: const Text(
          'The product will return to To buy and balances will be '
          'recalculated. Recorded repayments will remain unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Undo purchase'),
          ),
        ],
      ),
    );

    if (!_isActive(group) || confirmed != true) return;

    await _save(
      () => ref
          .read(shoppingListProvider.notifier)
          .undoPurchase(group, index, expectedItems: items),
    );
  }

  Future<void> _recordRepayment(
    HomeGroup group,
    GroupMember fromMember,
    GroupMember toMember,
    int maxCents,
  ) async {
    final amount = await showDialog<int>(
      context: context,
      builder: (context) => ShoppingRepaymentDialog(
        fromMember: fromMember,
        toMember: toMember,
        maxCents: maxCents,
      ),
    );

    if (!_isActive(group) || amount == null) return;

    await _save(
      () => ref
          .read(shoppingRepaymentsProvider.notifier)
          .registerRepayment(
            group,
            fromMember: fromMember,
            toMember: toMember,
            amountCents: amount,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final group = ref.watch(homeGroupsProvider).activeGroup;
    final shopping = ref.watch(shoppingListProvider);

    if (group == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Shopping List')),
        body: const Center(child: Text('Select a home group first.')),
      );
    }

    final items = shopping[group];

    if (items == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Shopping List')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final members =
        ref.watch(groupMembersProvider)[group.id] ?? const <GroupMember>[];

    final currentUid = ref.watch(currentUserIdProvider);
    final repaymentState = ref.watch(shoppingRepaymentsProvider)[group.id];

    return DefaultTabController(
      key: ValueKey(group.id),
      length: 3,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text('Shopping List'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'To buy'),
              Tab(text: 'History'),
              Tab(text: 'Balances'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_busy) const LinearProgressIndicator(),
            Expanded(
              child: TabBarView(
                children: [
                  ShoppingPendingList(
                    items: items,
                    busy: _busy,
                    onAdd: () => _addItem(group),
                    onBuy: (index) => _buyItem(group, items, members, index),
                    onEdit: (index) => _editItem(group, items, index),
                    onDelete: (index) => _deleteItem(group, items, index),
                  ),
                  ShoppingHistoryList(
                    items: items,
                    busy: _busy,
                    onEditProduct: (index) => _editItem(group, items, index),
                    onEditPurchase: (index) =>
                        _buyItem(group, items, members, index),
                    onUndoPurchase: (index) =>
                        _undoPurchase(group, items, index),
                  ),
                  if (repaymentState == null)
                    const Center(child: CircularProgressIndicator())
                  else
                    repaymentState.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, stackTrace) => Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Unable to load repayments.'),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(shoppingRepaymentsProvider),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                      data: (repayments) => ShoppingBalancesView(
                        items: items,
                        members: members,
                        repayments: repayments,
                        currentUserUid: currentUid,
                        busy: _busy,
                        onRecordRepayment: (fromMember, toMember, maxCents) {
                          _recordRepayment(
                            group,
                            fromMember,
                            toMember,
                            maxCents,
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
