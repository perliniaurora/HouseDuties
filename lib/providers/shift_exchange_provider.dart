import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/shift_exchange.dart';
import '../services/shift_exchange_service.dart';
import 'session_providers.dart';

final shiftExchangeServiceProvider = Provider<ShiftExchangeService>((ref) {
  return ShiftExchangeService();
});

final incomingShiftExchangesProvider = StreamProvider.autoDispose
    .family<List<ShiftExchange>, String>((ref, groupId) {
      final uid = ref.watch(currentUserIdProvider);
      return ref
          .watch(shiftExchangeServiceProvider)
          .watchIncoming(groupId, uid);
    });

final outgoingShiftExchangesProvider = StreamProvider.autoDispose
    .family<List<ShiftExchange>, String>((ref, groupId) {
      final uid = ref.watch(currentUserIdProvider);
      return ref
          .watch(shiftExchangeServiceProvider)
          .watchOutgoing(groupId, uid);
    });
