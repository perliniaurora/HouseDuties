import 'home_group.dart';

// HOME GROUPS STATE
enum GroupSyncStatus { loading, ready, failed }

class HomeGroupsState {
  final List<HomeGroup> groups;
  final HomeGroup? activeGroup;

  final GroupSyncStatus syncStatus;

  const HomeGroupsState({
    required this.groups,
    required this.activeGroup,
    this.syncStatus = GroupSyncStatus.ready,
  });

  Map<String, dynamic> toJson() {
    return {
      'groups': groups.map((group) => group.toJson()).toList(),
      'activeGroupId': activeGroup?.id,
    };
  }

  factory HomeGroupsState.fromJson(Map<String, dynamic> json) {
    final savedGroups = json['groups'] as List<dynamic>? ?? [];

    final groups = savedGroups
        .map((item) => HomeGroup.fromJson(item as Map<String, dynamic>))
        .toList();

    final activeId = json['activeGroupId'] as String?;

    HomeGroup? activeGroup;

    for (final group in groups) {
      if (group.id == activeId) {
        activeGroup = group;
        break;
      }
    }

    return HomeGroupsState(
      groups: groups,
      activeGroup: activeGroup,
      syncStatus: GroupSyncStatus.loading,
    );
  }
}
