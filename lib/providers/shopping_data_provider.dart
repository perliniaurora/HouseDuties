import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/home_groups_state.dart';
import '../models/shopping_group_data.dart';
import 'home_groups_provider.dart';
import 'service_providers.dart';

/// Purchases and repayments are observed together, keyed by group ID.
final shoppingDataForGroupProvider = StreamProvider.autoDispose
    .family<ShoppingGroupData, String>((ref, groupId) {
      final ready = ref.watch(
        homeGroupsProvider.select(
          (state) =>
              state.syncStatus == GroupSyncStatus.ready &&
              state.groups.any((group) => group.id == groupId),
        ),
      );
      if (!ready || groupId.isEmpty) {
        return const Stream<ShoppingGroupData>.empty();
      }
      return ref.watch(syncServiceProvider).watchShoppingData(groupId);
    });
