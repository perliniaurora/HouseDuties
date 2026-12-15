import 'home_group.dart';

// HOME GROUPS STATE
class HomeGroupsState {
  final List<HomeGroup> groups;
  final HomeGroup? activeGroup;

  const HomeGroupsState({
    required this.groups,
    required this.activeGroup,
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
        .map((item) =>
            HomeGroup.fromJson(item as Map<String, dynamic>))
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
    );
  }
}
