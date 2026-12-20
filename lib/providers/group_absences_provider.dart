import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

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