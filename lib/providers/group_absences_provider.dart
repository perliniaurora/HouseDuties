import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'home_groups_provider.dart';
import 'service_providers.dart';

typedef GroupAbsencesMap = Map<String, Set<String>>;

final groupAbsencesProvider = StreamProvider.autoDispose<GroupAbsencesMap>((
  ref,
) {
  final activeGroup = ref.watch(homeGroupsProvider).activeGroup;

  if (activeGroup == null || activeGroup.id.isEmpty) {
    return Stream.value(<String, Set<String>>{});
  }

  final syncService = ref.read(syncServiceProvider);
  return syncService.watchAbsences(activeGroup.id);
});

// A group-keyed stream for Home: a previous group's cached absence state
// must never be shown against the newly selected group's roommates.
final groupAbsencesForGroupProvider = StreamProvider.autoDispose
    .family<GroupAbsencesMap, String>((ref, groupId) {
      return ref.watch(syncServiceProvider).watchAbsences(groupId);
    });
