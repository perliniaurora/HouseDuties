import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/group_member.dart';
import '../models/home_group.dart';
import '../models/home_groups_state.dart';
import '../models/shopping_repayment.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';
import 'session_providers.dart';
import 'shopping_data_provider.dart';

typedef ShoppingRepaymentsState =
    Map<String, AsyncValue<List<ShoppingRepayment>>>;

class ShoppingRepaymentsNotifier extends Notifier<ShoppingRepaymentsState> {
  @override
  ShoppingRepaymentsState build() {
    final ids = ref.watch(
      homeGroupsProvider.select((state) {
        if (state.syncStatus != GroupSyncStatus.ready) return '';
        final ids =
            state.groups
                .map((group) => group.id)
                .where((id) => id.isNotEmpty)
                .toList()
              ..sort();
        return ids.join(',');
      }),
    );
    if (ids.isEmpty) return {};
    return {
      for (final id in ids.split(','))
        id: ref
            .watch(shoppingDataForGroupProvider(id))
            .whenData((data) => data.repayments),
    };
  }

  Future<void> registerRepayment(
    HomeGroup group, {
    required GroupMember fromMember,
    required GroupMember toMember,
    required int amountCents,
  }) async {
    if (group.id.isEmpty) {
      throw StateError('Invalid home group.');
    }

    final currentUid = ref.read(currentUserIdProvider);

    await ref
        .read(syncServiceProvider)
        .registerShoppingRepayment(
          groupId: group.id,
          fromMember: fromMember,
          toMember: toMember,
          amountCents: amountCents,
          recordedByUid: currentUid,
        );
  }
}

final shoppingRepaymentsProvider =
    NotifierProvider<ShoppingRepaymentsNotifier, ShoppingRepaymentsState>(
      ShoppingRepaymentsNotifier.new,
    );
