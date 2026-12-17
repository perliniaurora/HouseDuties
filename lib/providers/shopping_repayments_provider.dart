import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/group_member.dart';
import '../models/home_group.dart';
import '../models/shopping_repayment.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';
import 'session_providers.dart';

typedef ShoppingRepaymentsState =
    Map<String, AsyncValue<List<ShoppingRepayment>>>;

class ShoppingRepaymentsNotifier extends Notifier<ShoppingRepaymentsState> {
  @override
  ShoppingRepaymentsState build() {
    ref.watch(
      homeGroupsProvider.select((value) {
        final ids =
            value.groups
                .map((group) => group.id)
                .where((id) => id.isNotEmpty)
                .toList()
              ..sort();

        return ids.join(',');
      }),
    );

    final groups = ref.read(homeGroupsProvider).groups;
    final sync = ref.watch(syncServiceProvider);

    final subscriptions = <StreamSubscription<List<ShoppingRepayment>>>[];

    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final subscription = sync
          .watchShoppingRepayments(group.id)
          .listen(
            (repayments) {
              if (disposed) return;

              state = {...state, group.id: AsyncData(repayments)};
            },
            onError: (Object error, StackTrace stackTrace) {
              if (disposed) return;

              debugPrint('Shopping repayments sync error: $error');

              state = {...state, group.id: AsyncError(error, stackTrace)};
            },
          );

      subscriptions.add(subscription);
    }

    ref.onDispose(() {
      disposed = true;

      for (final subscription in subscriptions) {
        unawaited(subscription.cancel());
      }
    });

    return {
      for (final group in groups)
        if (group.id.isNotEmpty)
          group.id: const AsyncLoading<List<ShoppingRepayment>>(),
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
