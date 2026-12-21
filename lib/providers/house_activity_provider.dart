import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/house_activity.dart';
import 'service_providers.dart';

final houseActivityProvider = StreamProvider.autoDispose
    .family<List<HouseActivity>, String>((ref, groupId) {
      return ref.watch(syncServiceProvider).watchHouseActivity(groupId);
    });
