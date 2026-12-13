





/*

import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'notifications.dart';
import 'storage.dart';
import 'sync_service.dart';
import 'weather_api.dart';

// Alias di tipo per evitare generic annidati
typedef RoomTasksMap = Map<String, List<CleaningTask>>;
typedef GroupTasksMap = Map<HomeGroup, RoomTasksMap>;
typedef GroupShoppingMap = Map<HomeGroup, List<ShoppingItem>>;
typedef WeeklyShiftsMap = Map<String, List<CleaningShift>>;
typedef GroupScheduleMap = Map<HomeGroup, WeeklyShiftsMap>;
typedef GroupMembersMap = Map<String, List<GroupMember>>;

// LAB 5 - Storage provider
final storageProvider = Provider<AppStorage>((ref) {
  throw UnimplementedError('storageProvider is set in main()');
});

// Firestore sync service provider
final syncServiceProvider = Provider<GroupSyncService>((ref) {
  return GroupSyncService();
});

// Current authenticated user info injected per session
final currentUserIdProvider = Provider<String>((ref) {
  throw UnimplementedError('currentUserIdProvider is set in main()');
});

final currentUserDisplayNameProvider = Provider<String>((ref) {
  return '';
});

// LAB 5 - Notifications service
final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(),
);

// GROUP MEMBER MODEL
class GroupMember {
  final String uid;
  final String name;

  const GroupMember({
    required this.uid,
    required this.name,
  });

  String get displayName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? 'Member ($uid)' : trimmed;
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'name': name,
    };
  }

  factory GroupMember.fromJson(Map<String, dynamic> json) {
    return GroupMember(
      uid: json['uid'] as String? ?? '',
      name: json['name'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GroupMember &&
        other.uid == uid &&
        other.name == name;
  }

  @override
  int get hashCode => Object.hash(uid, name);
}

// HOME GROUP MODEL
class HomeGroup {
  final String id;
  final String name;
  final String location;

  const HomeGroup({
    this.id = '',
    required this.name,
    required this.location,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HomeGroup || runtimeType != other.runtimeType) {
      return false;
    }
    if (id.isNotEmpty && other.id.isNotEmpty) {
      return id == other.id;
    }
    return name == other.name && location == other.location;
  }

  @override
  int get hashCode {
    if (id.isNotEmpty) return id.hashCode;
    return Object.hash(name, location);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'location': location,
    };
  }

  factory HomeGroup.fromJson(Map<String, dynamic> json) {
    return HomeGroup(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      location: json['location'] as String? ?? '',
    );
  }
}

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

// HOME GROUPS NOTIFIER (sincronizzato con Firestore)
class HomeGroupsNotifier extends Notifier<HomeGroupsState> {
  StreamSubscription<List<HomeGroup>>? _sub;

  @override
  HomeGroupsState build() {
    final storage = ref.watch(storageProvider);
    final sync = ref.watch(syncServiceProvider);
    final uid = ref.watch(currentUserIdProvider);

    listenSelf(
      (previous, next) => storage.write('homeGroups', next.toJson()),
    );

    _sub?.cancel();
    _sub = sync.watchGroupsForUser(uid).listen((groups) {
      final currentActive = state.activeGroup;
      HomeGroup? nextActive;

      if (currentActive != null) {
        for (final g in groups) {
          if (g.id == currentActive.id) {
            nextActive = g;
            break;
          }
        }
      }

      nextActive ??= groups.isNotEmpty ? groups.first : null;

      final sameGroups = state.groups.length == groups.length &&
          [
            for (int i = 0; i < groups.length; i++)
              state.groups[i].id == groups[i].id &&
                  state.groups[i].name == groups[i].name &&
                  state.groups[i].location == groups[i].location,
          ].every((same) => same);

      final sameActive = state.activeGroup?.id == nextActive?.id &&
          state.activeGroup?.name == nextActive?.name &&
          state.activeGroup?.location == nextActive?.location;

      if (sameGroups && sameActive) {
        return;
      }

      state = HomeGroupsState(
        groups: groups,
        activeGroup: nextActive,
      );
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    final saved = storage.read('homeGroups');
    if (saved is Map<String, dynamic>) {
      return HomeGroupsState.fromJson(saved);
    }

    return const HomeGroupsState(
      groups: [],
      activeGroup: null,
    );
  }

  Future<void> addGroup(String name, String location) async {
    final groupName = name.trim();
    final groupLocation = location.trim();
    if (groupName.isEmpty || groupLocation.isEmpty) return;

    final uid = ref.read(currentUserIdProvider);
    final profileName = ref.read(accountProfileProvider).name;
    final displayName = profileName.isNotEmpty
        ? profileName
        : ref.read(currentUserDisplayNameProvider);

    final created = await ref.read(syncServiceProvider).createGroup(
          uid: uid,
          name: groupName,
          location: groupLocation,
          creatorDisplayName: displayName,
        );

    final updatedGroups = [
      for (final g in state.groups)
        if (g.id != created.id) g,
      created,
    ];

    state = HomeGroupsState(
      groups: updatedGroups,
      activeGroup: created,
    );
  }

  Future<bool> joinGroup(String groupId) async {
    final uid = ref.read(currentUserIdProvider);
    final profileName = ref.read(accountProfileProvider).name;
    final displayName = profileName.isNotEmpty
        ? profileName
        : ref.read(currentUserDisplayNameProvider);

    final ok = await ref.read(syncServiceProvider).joinGroupById(
          groupId: groupId,
          uid: uid,
          displayName: displayName,
        );

    if (ok) {
      state = HomeGroupsState(
        groups: state.groups,
        activeGroup: HomeGroup(
          id: groupId.trim(),
          name: state.activeGroup?.name ?? '',
          location: state.activeGroup?.location ?? '',
        ),
      );
    }

    return ok;
  }

  void selectGroup(HomeGroup group) {
    state = HomeGroupsState(
      groups: state.groups,
      activeGroup: group,
    );
  }

Future<void> updateGroup(
    HomeGroup group, {
    required String name,
    required String location,
  }) async {
    final groupName = name.trim();
    final groupLocation = location.trim();
    if (groupName.isEmpty || groupLocation.isEmpty || group.id.isEmpty) {
      return;
    }

    await ref.read(syncServiceProvider).updateGroup(
          groupId: group.id,
          name: groupName,
          location: groupLocation,
        );

    final updatedGroup = HomeGroup(
      id: group.id,
      name: groupName,
      location: groupLocation,
    );

    final updatedGroups = [
      for (final g in state.groups)
        if (g.id == group.id) updatedGroup else g,
    ];

    state = HomeGroupsState(
      groups: updatedGroups,
      activeGroup:
          state.activeGroup?.id == group.id ? updatedGroup : state.activeGroup,
    );
  }

  Future<void> deleteGroup(HomeGroup group) async {
    if (group.id.isEmpty) return;

    await ref.read(syncServiceProvider).deleteGroup(group.id);

    final remainingGroups =
        state.groups.where((g) => g.id != group.id).toList();

    final nextActive = state.activeGroup?.id == group.id
        ? (remainingGroups.isNotEmpty ? remainingGroups.first : null)
        : state.activeGroup;

    state = HomeGroupsState(
      groups: remainingGroups,
      activeGroup: nextActive,
    );
  }


}

final homeGroupsProvider =
    NotifierProvider<HomeGroupsNotifier, HomeGroupsState>(
  HomeGroupsNotifier.new,
);

// CLEANING TASK MODEL
class CleaningTask {
  final String name;
  final bool isCompleted;

  const CleaningTask({
    required this.name,
    this.isCompleted = false,
  });

  CleaningTask copyWith({
    String? name,
    bool? isCompleted,
  }) {
    return CleaningTask(
      name: name ?? this.name,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'isCompleted': isCompleted,
    };
  }

  factory CleaningTask.fromJson(Map<String, dynamic> json) {
    return CleaningTask(
      name: json['name'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}

RoomTasksMap initialCleaningTasks() {
  return {
    'Kitchen': [
      const CleaningTask(name: 'Wash the dishes'),
      const CleaningTask(name: 'Clean the stove'),
      const CleaningTask(name: 'Take out the trash'),
    ],
    'Bathroom': [
      const CleaningTask(name: 'Clean the sink'),
      const CleaningTask(name: 'Clean the shower'),
      const CleaningTask(name: 'Clean the toilet'),
    ],
    'Living Room': [
      const CleaningTask(name: 'Vacuum the floor'),
      const CleaningTask(name: 'Dust the furniture'),
      const CleaningTask(name: 'Tidy up the room'),
    ],
  };
}

// CLEANING TASKS NOTIFIER (sincronizzato per gruppo attivo)
class CleaningTasksNotifier extends Notifier<GroupTasksMap> {
  StreamSubscription<RoomTasksMap>? _sub;
  String? _lastGroupId;

  bool _roomsEqual(RoomTasksMap a, RoomTasksMap b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final otherTasks = b[entry.key];
      if (otherTasks == null || otherTasks.length != entry.value.length) {
        return false;
      }
      for (int i = 0; i < entry.value.length; i++) {
        if (entry.value[i].name != otherTasks[i].name ||
            entry.value[i].isCompleted != otherTasks[i].isCompleted) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  GroupTasksMap build() {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final sync = ref.watch(syncServiceProvider);

    _sub?.cancel();

    if (activeGroup == null || activeGroup.id.isEmpty) {
      _lastGroupId = null;
      return {};
    }

    final sameGroupAsBefore = _lastGroupId == activeGroup.id;
    _lastGroupId = activeGroup.id;

    _sub = sync.watchCleaningTasks(activeGroup.id).listen((rooms) {
      final currentRooms = state[activeGroup];
      if (currentRooms != null && _roomsEqual(currentRooms, rooms)) {
        return;
      }

      state = {
        ...state,
        activeGroup: rooms,
      };
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    if (sameGroupAsBefore && state.containsKey(activeGroup)) {
      return state;
    }

    return {};
  }

  RoomTasksMap roomsFor(HomeGroup group) {
    return state[group] ?? initialCleaningTasks();
  }

  Future<bool> addRoom(HomeGroup group, String roomName) async {
    final name = roomName.trim();
    if (name.isEmpty || group.id.isEmpty) return false;

    final rooms = roomsFor(group);
    final alreadyExists = rooms.keys.any(
      (room) => room.toLowerCase() == name.toLowerCase(),
    );
    if (alreadyExists) return false;

    final updated = {
      ...rooms,
      name: <CleaningTask>[],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
    return true;
  }

  Future<void> addTask(
    HomeGroup group,
    String roomName,
    String taskName,
  ) async {
    final name = taskName.trim();
    if (name.isEmpty || group.id.isEmpty) return;

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];
    if (tasks == null) return;

    final updated = {
      ...rooms,
      roomName: [
        ...tasks,
        CleaningTask(name: name),
      ],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }

  Future<void> setTaskCompleted(
    HomeGroup group,
    String roomName,
    int taskIndex,
    bool isCompleted,
  ) async {
    if (group.id.isEmpty) return;

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];
    if (tasks == null || taskIndex < 0 || taskIndex >= tasks.length) {
      return;
    }

    final updatedTasks = List<CleaningTask>.from(tasks);
    updatedTasks[taskIndex] = tasks[taskIndex].copyWith(
      isCompleted: isCompleted,
    );

    final updated = {
      ...rooms,
      roomName: updatedTasks,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }

  Future<void> deleteTask(
    HomeGroup group,
    String roomName,
    int taskIndex,
  ) async {
    if (group.id.isEmpty) return;

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];
    if (tasks == null || taskIndex < 0 || taskIndex >= tasks.length) {
      return;
    }

    final updatedTasks = List<CleaningTask>.from(tasks)
      ..removeAt(taskIndex);

    final updated = {
      ...rooms,
      roomName: updatedTasks,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }

  Future<bool> renameRoom(
    HomeGroup group,
    String oldRoomName,
    String newRoomName,
  ) async {
    final trimmed = newRoomName.trim();
    if (trimmed.isEmpty || group.id.isEmpty) return false;
    if (trimmed == oldRoomName) return true;

    final rooms = roomsFor(group);
    if (!rooms.containsKey(oldRoomName)) return false;

    final alreadyExists = rooms.keys.any(
      (room) =>
          room != oldRoomName &&
          room.toLowerCase() == trimmed.toLowerCase(),
    );
    if (alreadyExists) return false;

    final updated = <String, List<CleaningTask>>{
      for (final entry in rooms.entries)
        if (entry.key == oldRoomName)
          trimmed: entry.value
        else
          entry.key: entry.value,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
    return true;
  }

  Future<void> deleteRoom(
    HomeGroup group,
    String roomName,
  ) async {
    if (group.id.isEmpty) return;

    final rooms = roomsFor(group);
    if (!rooms.containsKey(roomName)) return;

    final updated = <String, List<CleaningTask>>{
      for (final entry in rooms.entries)
        if (entry.key != roomName) entry.key: entry.value,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }
}

final cleaningTasksProvider =
    NotifierProvider<CleaningTasksNotifier, GroupTasksMap>(
  CleaningTasksNotifier.new,
);


/*
// SHOPPING ITEM MODEL
class ShoppingItem {
  final String name;
  final bool isBought;

  const ShoppingItem({
    required this.name,
    this.isBought = false,
  });

  ShoppingItem copyWith({
    String? name,
    bool? isBought,
  }) {
    return ShoppingItem(
      name: name ?? this.name,
      isBought: isBought ?? this.isBought,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'isBought': isBought,
    };
  }

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    return ShoppingItem(
      name: json['name'] as String? ?? '',
      isBought: json['isBought'] as bool? ?? false,
    );
  }
}

List<ShoppingItem> initialShoppingItems() {
  return [
    const ShoppingItem(name: 'Dish soap'),
    const ShoppingItem(name: 'Sponges'),
    const ShoppingItem(name: 'Trash bags'),
    const ShoppingItem(name: 'Bathroom cleaner'),
    const ShoppingItem(name: 'Laundry detergent'),
  ];
}

// SHOPPING LIST NOTIFIER (sincronizzato per gruppo attivo)
class ShoppingListNotifier extends Notifier<GroupShoppingMap> {
  StreamSubscription<List<ShoppingItem>>? _sub;

  @override
  GroupShoppingMap build() {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final sync = ref.watch(syncServiceProvider);

    _sub?.cancel();

    if (activeGroup == null || activeGroup.id.isEmpty) {
      return {};
    }

    _sub = sync.watchShoppingList(activeGroup.id).listen((items) {
      state = {
        ...state,
        activeGroup: items,
      };
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    return {};
  }

  List<ShoppingItem> itemsFor(HomeGroup group) {
    return state[group] ?? initialShoppingItems();
  }

  Future<void> addItem(HomeGroup group, String itemName) async {
    final name = itemName.trim();
    if (name.isEmpty || group.id.isEmpty) return;

    final updated = [
      ...itemsFor(group),
      ShoppingItem(name: name),
    ];

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }


  Future<void> removeItem(HomeGroup group, int itemIndex) async {
    if (group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items)..removeAt(itemIndex);

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> renameItem(
    HomeGroup group,
    int itemIndex,
    String newName,
  ) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items);
    updated[itemIndex] = items[itemIndex].copyWith(name: trimmed);

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> setItemBought(
    HomeGroup group,
    int itemIndex,
    bool isBought,
  ) async {
    if (group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items);
    updated[itemIndex] = items[itemIndex].copyWith(isBought: isBought);

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }
}

final shoppingListProvider =
    NotifierProvider<ShoppingListNotifier, GroupShoppingMap>(
  ShoppingListNotifier.new,
);
*/

// SHOPPING ITEM MODEL
class ShoppingItem {
  final String name;
  final int quantity;
  final bool isBought;

  const ShoppingItem({
    required this.name,
    this.quantity = 1,
    this.isBought = false,
  });

  ShoppingItem copyWith({
    String? name,
    int? quantity,
    bool? isBought,
  }) {
    return ShoppingItem(
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      isBought: isBought ?? this.isBought,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'quantity': quantity,
      'isBought': isBought,
    };
  }

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    final rawQty = json['quantity'];
    final parsedQty = rawQty is int
        ? rawQty
        : int.tryParse(rawQty?.toString() ?? '') ?? 1;

    return ShoppingItem(
      name: json['name'] as String? ?? '',
      quantity: parsedQty < 1 ? 1 : parsedQty,
      isBought: json['isBought'] as bool? ?? false,
    );
  }
}

List<ShoppingItem> initialShoppingItems() {
  return [
    const ShoppingItem(name: 'Dish soap'),
    const ShoppingItem(name: 'Sponges'),
    const ShoppingItem(name: 'Trash bags'),
    const ShoppingItem(name: 'Bathroom cleaner'),
    const ShoppingItem(name: 'Laundry detergent'),
  ];
}

// SHOPPING LIST NOTIFIER (sincronizzato per gruppo attivo)
class ShoppingListNotifier extends Notifier<GroupShoppingMap> {
  StreamSubscription<List<ShoppingItem>>? _sub;

  @override
  GroupShoppingMap build() {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final sync = ref.watch(syncServiceProvider);

    _sub?.cancel();

    if (activeGroup == null || activeGroup.id.isEmpty) {
      return {};
    }

    _sub = sync.watchShoppingList(activeGroup.id).listen((items) {
      state = {
        ...state,
        activeGroup: items,
      };
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    return {};
  }

  List<ShoppingItem> itemsFor(HomeGroup group) {
    return state[group] ?? initialShoppingItems();
  }

  Future<void> addItem(
    HomeGroup group,
    String itemName, {
    int quantity = 1,
  }) async {
    final name = itemName.trim();
    if (name.isEmpty || group.id.isEmpty) return;

    final safeQty = quantity < 1 ? 1 : quantity;

    final updated = [
      ...itemsFor(group),
      ShoppingItem(name: name, quantity: safeQty),
    ];

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> updateItem(
    HomeGroup group,
    int itemIndex,
    String newName,
    int newQuantity,
  ) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final safeQty = newQuantity < 1 ? 1 : newQuantity;

    final updated = List<ShoppingItem>.from(items);
    updated[itemIndex] = items[itemIndex].copyWith(
      name: trimmed,
      quantity: safeQty,
    );

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> renameItem(
    HomeGroup group,
    int itemIndex,
    String newName,
  ) async {
    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    await updateItem(
      group,
      itemIndex,
      newName,
      items[itemIndex].quantity,
    );
  }

  Future<void> removeItem(HomeGroup group, int itemIndex) async {
    if (group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items)..removeAt(itemIndex);

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> setItemBought(
    HomeGroup group,
    int itemIndex,
    bool isBought,
  ) async {
    if (group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items);
    updated[itemIndex] = items[itemIndex].copyWith(isBought: isBought);

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }
}

final shoppingListProvider =
    NotifierProvider<ShoppingListNotifier, GroupShoppingMap>(
  ShoppingListNotifier.new,
);

// WEEKLY SCHEDULE MODEL
class CleaningShift {
  final String task;
  final String room;
  final String assignedTo;
  final String assignedToUid;
  final bool isCompleted;

  const CleaningShift({
    required this.task,
    required this.room,
    required this.assignedTo,
    this.assignedToUid = '',
    this.isCompleted = false,
  });

  CleaningShift copyWith({
    String? task,
    String? room,
    String? assignedTo,
    String? assignedToUid,
    bool? isCompleted,
  }) {
    return CleaningShift(
      task: task ?? this.task,
      room: room ?? this.room,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedToUid: assignedToUid ?? this.assignedToUid,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'task': task,
      'room': room,
      'assignedTo': assignedTo,
      'assignedToUid': assignedToUid,
      'isCompleted': isCompleted,
    };
  }

  factory CleaningShift.fromJson(Map<String, dynamic> json) {
    return CleaningShift(
      task: json['task'] as String? ?? '',
      room: json['room'] as String? ?? '',
      assignedTo: json['assignedTo'] as String? ?? '',
      assignedToUid: json['assignedToUid'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}

WeeklyShiftsMap initialWeeklySchedule() {
  return {
    'Monday': [],
    'Tuesday': [],
    'Wednesday': [],
    'Thursday': [],
    'Friday': [],
    'Saturday': [],
    'Sunday': [],
  };
}


/*
// WEEKLY SCHEDULE NOTIFIER (sincronizzato per gruppo attivo)
class WeeklyScheduleNotifier extends Notifier<GroupScheduleMap> {
  @override
  GroupScheduleMap build() {
    ref.watch(homeGroupsProvider.select((value) {
      final ids = value.groups
          .map((group) => group.id)
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();

      return ids.join(',');
    }));

    final groups = ref.read(homeGroupsProvider).groups;
    final sync = ref.watch(syncServiceProvider);

    final subscriptions =
        <StreamSubscription<WeeklyShiftsMap>>[];

    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final subscription =
          sync.watchWeeklySchedule(group.id).listen(
        (schedule) {
          if (disposed) return;

          state = {
            ...state,
            group: schedule,
          };
        },
        onError: (Object error, StackTrace stackTrace) {
          if (disposed) return;
          debugPrint('Weekly schedule sync error: $error');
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

    return {};
  }

  WeeklyShiftsMap shiftsFor(HomeGroup group) {
    return state[group] ?? initialWeeklySchedule();
  }

  Future<void> addShift(
    HomeGroup group,
    String day,
    CleaningShift shift,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null) return;

    final updated = {
      ...schedule,
      day: [...shifts, shift],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

  Future<void> setShiftCompleted(
    HomeGroup group,
    String day,
    int shiftIndex,
    bool isCompleted,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts);
    updatedShifts[shiftIndex] = shifts[shiftIndex].copyWith(
      isCompleted: isCompleted,
    );

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }
}*/



// WEEKLY SCHEDULE NOTIFIER (sincronizzato per gruppo attivo + reset settimanale)
class WeeklyScheduleNotifier extends Notifier<GroupScheduleMap> {
  static String currentWeekKey([DateTime? now]) {
    final current = now ?? DateTime.now();
    final monday = DateTime(
      current.year,
      current.month,
      current.day,
    ).subtract(Duration(days: current.weekday - 1));

    final y = monday.year.toString().padLeft(4, '0');
    final m = monday.month.toString().padLeft(2, '0');
    final d = monday.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  final Set<String> _resettingGroups = <String>{};

  bool _scheduleHasCompletedShifts(WeeklyShiftsMap schedule) {
    for (final shifts in schedule.values) {
      for (final shift in shifts) {
        if (shift.isCompleted) return true;
      }
    }
    return false;
  }

  WeeklyShiftsMap _resetCompletedShifts(WeeklyShiftsMap schedule) {
    return {
      for (final entry in schedule.entries)
        entry.key: [
          for (final shift in entry.value)
            shift.copyWith(isCompleted: false),
        ],
    };
  }

  Future<void> _maybeResetForNewWeek(
    HomeGroup group,
    WeeklyShiftsMap schedule,
  ) async {
    if (group.id.isEmpty) return;

    final storage = ref.read(storageProvider);
    final weekKey = currentWeekKey();
    final storageKey = 'weeklyScheduleLastWeek_${group.id}';
    final lastWeek = storage.read(storageKey) as String?;

    if (lastWeek == null) {
      await storage.write(storageKey, weekKey);
      return;
    }

    if (lastWeek == weekKey) {
      return;
    }

    await storage.write(storageKey, weekKey);

    if (!_scheduleHasCompletedShifts(schedule)) {
      return;
    }

    if (_resettingGroups.contains(group.id)) {
      return;
    }

    _resettingGroups.add(group.id);
    try {
      final resetSchedule = _resetCompletedShifts(schedule);
      state = {
        ...state,
        group: resetSchedule,
      };
      await ref.read(syncServiceProvider).updateWeeklySchedule(
            group.id,
            resetSchedule,
          );
    } finally {
      _resettingGroups.remove(group.id);
    }
  }

  Future<void> checkWeekRollover() async {
    final groups = ref.read(homeGroupsProvider).groups;
    for (final group in groups) {
      if (group.id.isEmpty) continue;
      final currentSchedule = state[group];
      if (currentSchedule != null) {
        await _maybeResetForNewWeek(group, currentSchedule);
      } else {
        final storage = ref.read(storageProvider);
        await storage.write(
          'weeklyScheduleLastWeek_${group.id}',
          currentWeekKey(),
        );
      }
    }
  }

  @override
  GroupScheduleMap build() {
    ref.watch(homeGroupsProvider.select((value) {
      final ids = value.groups
          .map((group) => group.id)
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();

      return ids.join(',');
    }));

    final groups = ref.read(homeGroupsProvider).groups;
    final sync = ref.watch(syncServiceProvider);

    final subscriptions =
        <StreamSubscription<WeeklyShiftsMap>>[];

    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final subscription =
          sync.watchWeeklySchedule(group.id).listen(
        (schedule) {
          if (disposed) return;

          state = {
            ...state,
            group: schedule,
          };

          unawaited(_maybeResetForNewWeek(group, schedule));
        },
        onError: (Object error, StackTrace stackTrace) {
          if (disposed) return;
          debugPrint('Weekly schedule sync error: $error');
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

    return {};
  }

  WeeklyShiftsMap shiftsFor(HomeGroup group) {
    return state[group] ?? initialWeeklySchedule();
  }

  Future<void> addShift(
    HomeGroup group,
    String day,
    CleaningShift shift,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null) return;

    final updated = {
      ...schedule,
      day: [...shifts, shift],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

  Future<void> setShiftCompleted(
    HomeGroup group,
    String day,
    int shiftIndex,
    bool isCompleted,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts);
    updatedShifts[shiftIndex] = shifts[shiftIndex].copyWith(
      isCompleted: isCompleted,
    );

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

Future<void> updateShift(
    HomeGroup group,
    String day,
    int shiftIndex,
    CleaningShift updatedShift,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts);
    updatedShifts[shiftIndex] = updatedShift;

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

  Future<void> deleteShift(
    HomeGroup group,
    String day,
    int shiftIndex,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts)
      ..removeAt(shiftIndex);

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }



}


final weeklyScheduleProvider =
    NotifierProvider<WeeklyScheduleNotifier, GroupScheduleMap>(
  WeeklyScheduleNotifier.new,
);

// GROUP MEMBERS (sincronizzati per gruppo attivo)
class GroupMembersNotifier extends Notifier<GroupMembersMap> {
  StreamSubscription<List<GroupMember>>? _sub;

  @override
  GroupMembersMap build() {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final sync = ref.watch(syncServiceProvider);

    _sub?.cancel();

    if (activeGroup == null || activeGroup.id.isEmpty) {
      return {};
    }

    _sub = sync.watchMembers(activeGroup.id).listen((members) {
      state = {
        ...state,
        activeGroup.id: members,
      };
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    return {};
  }

  Future<bool> addMember(HomeGroup group, String memberName) async {
    final name = memberName.trim();
    if (name.isEmpty || group.id.isEmpty) return false;

    final current = state[group.id] ?? const <GroupMember>[];
    if (current.any(
      (member) => member.name.trim().toLowerCase() == name.toLowerCase(),
    )) {
      return false;
    }

    final memberUid = 'local_${DateTime.now().millisecondsSinceEpoch}';
    final updated = [...current, GroupMember(uid: memberUid, name: name)];

    state = {
      ...state,
      group.id: updated,
    };

    await ref.read(syncServiceProvider).upsertMember(
          groupId: group.id,
          uid: memberUid,
          displayName: name,
          includeInMemberUids: false,
        );
    return true;
  }

  Future<void> removeMember(HomeGroup group, GroupMember member) async {
    if (group.id.isEmpty || member.uid.isEmpty) return;

    final current = state[group.id] ?? const <GroupMember>[];
    final updated =
        current.where((item) => item.uid != member.uid).toList();

    state = {
      ...state,
      group.id: updated,
    };

    await ref.read(syncServiceProvider).removeMemberFromGroup(
          groupId: group.id,
          uid: member.uid,
          displayName: member.name,
        );
  }
}

final groupMembersProvider =
    NotifierProvider<GroupMembersNotifier, GroupMembersMap>(
  GroupMembersNotifier.new,
);

// ACCOUNT PROFILE
class AccountProfile {
  final String name;
  final String email;

  const AccountProfile({
    this.name = '',
    this.email = '',
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'email': email,
    };
  }

  factory AccountProfile.fromJson(Map<String, dynamic> json) {
    return AccountProfile(
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
    );
  }
}

class AccountProfileNotifier extends Notifier<AccountProfile> {
  @override
  AccountProfile build() {
    final storage = ref.watch(storageProvider);

    listenSelf((previous, next) {
      storage.write('accountProfile', next.toJson());
    });

    final saved = storage.read('accountProfile');
    if (saved is Map<String, dynamic>) {
      return AccountProfile.fromJson(saved);
    }

    return const AccountProfile();
  }

  void updateProfile(String name, String email) {
    state = AccountProfile(
      name: name.trim(),
      email: email.trim(),
    );
  }
}

final accountProfileProvider =
    NotifierProvider<AccountProfileNotifier, AccountProfile>(
  AccountProfileNotifier.new,
);

// DAILY REMINDER SETTINGS
class ReminderSettings {
  final bool reminder;
  final bool weatherAlerts;

  const ReminderSettings({
    this.reminder = false,
    this.weatherAlerts = false,
  });

  ReminderSettings copyWith({
    bool? reminder,
    bool? weatherAlerts,
  }) {
    return ReminderSettings(
      reminder: reminder ?? this.reminder,
      weatherAlerts: weatherAlerts ?? this.weatherAlerts,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'reminder': reminder,
      'weatherAlerts': weatherAlerts,
    };
  }

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    return ReminderSettings(
      reminder: json['reminder'] as bool? ?? false,
      weatherAlerts: json['weatherAlerts'] as bool? ??
          json['reminder'] as bool? ??
          false,
    );
  }
}

class ReminderSettingsNotifier extends Notifier<ReminderSettings> {
  final _weatherService = WeatherService();

  final _forecastCache = <
      String,
      ({DateTime fetchedAt, Future<List<DayForecast>> forecast})
  >{};

  int _weatherCheckVersion = 0;
  int _generalRainVersion = 0;
  bool _weatherSuspended = false;

  bool _isAssignedToCurrentUser(CleaningShift shift) {
    final currentUid = ref.read(currentUserIdProvider).trim();
    if (shift.assignedToUid.trim().isNotEmpty) {
      return currentUid.isNotEmpty &&
          shift.assignedToUid.trim() == currentUid;
    }

    final profileName =
        ref.read(accountProfileProvider).name.trim().toLowerCase();
    return profileName.isNotEmpty &&
        shift.assignedTo.trim().toLowerCase() == profileName;
  }

  Future<bool> setWeatherAlerts(bool on) async {
    final reminders = ref.read(reminderServiceProvider);

    if (on && !await reminders.requestPermission()) {
      return false;
    }

    if (!ref.mounted) return false;

    state = state.copyWith(weatherAlerts: on);

    if (on) {
      _weatherSuspended = false;

      unawaited(refreshGeneralRainAlerts());
      unawaited(_checkWeatherReminders(++_weatherCheckVersion));
    } else {
      ++_generalRainVersion;
      ++_weatherCheckVersion;

      await reminders.cancelGeneralRainAlerts();
    }

    return true;
  }

  Future<void> stopWeatherAlertsForSession() async {
    _weatherSuspended = true;
    ++_generalRainVersion;
    ++_weatherCheckVersion;

    await ref.read(reminderServiceProvider)
        .cancelGeneralRainAlerts();
  }

  void refreshWeatherAlerts() {
    if (!state.weatherAlerts || _weatherSuspended) return;

    unawaited(refreshGeneralRainAlerts());
    unawaited(_checkWeatherReminders(++_weatherCheckVersion));
  }

  void resumeWeatherAlertsForSession() {
    _weatherSuspended = false;
    refreshWeatherAlerts();
  }

  Future<void> refreshGeneralRainAlerts() async {
    final version = ++_generalRainVersion;

    if (!state.weatherAlerts || _weatherSuspended) return;

    try {
      final groups = ref.read(homeGroupsProvider).groups;
      final storage = ref.read(storageProvider);
      final reminders = ref.read(reminderServiceProvider);

      final cities = <String, String>{};

      for (final group in groups) {
        final city = group.location.trim();

        if (group.id.isNotEmpty && city.isNotEmpty) {
          cities[city.toLowerCase()] = city;
        }
      }

      final saved = storage.read('generalRainAlertTimes');

      final previousTimes = <String, String>{
        if (saved is Map)
          for (final entry in saved.entries)
            if (entry.key is String && entry.value is String)
              entry.key as String: entry.value as String,
      };

      final plannedTimes = <String, String>{};

      final candidates = <
          ({String key, DateTime at, String body})
      >[];

      for (final city in cities.values) {
        final forecast = await _forecastFor(city);

        if (!ref.mounted ||
            version != _generalRainVersion ||
            !state.weatherAlerts ||
            _weatherSuspended) {
          return;
        }

        for (final day in forecast) {
          final rain = day.firstRainAtUtc;
          final now = DateTime.now().toUtc();

          if (!day.hasRain ||
              rain == null ||
              !rain.isAfter(now)) {
            continue;
          }

          final date =
              day.date.toIso8601String().substring(0, 10);

          final key = '${city.toLowerCase()}|$date';

          final previousTime = DateTime.tryParse(
            previousTimes[key] ?? '',
          );

          if (previousTime != null &&
              !previousTime.isAfter(now)) {
            plannedTimes[key] =
                previousTime.toIso8601String();
            continue;
          }

          var at = rain.subtract(
            const Duration(hours: 1),
          );

          if (!at.isAfter(now)) {
            at = previousTime ??
                now.add(const Duration(seconds: 10));
          }

          candidates.add((
            key: key,
            at: at,
            body: 'Rain expected in $city on '
                '${day.date.day}/${day.date.month}. '
                'Remember to bring your laundry inside '
                'and close the windows!',
          ));
        }
      }

      if (!ref.mounted ||
          version != _generalRainVersion ||
          !state.weatherAlerts ||
          _weatherSuspended) {
        return;
      }

      candidates.sort((a, b) => a.at.compareTo(b.at));

      final alerts = <
          int,
          ({DateTime at, String body})
      >{};

      var id = 200;

      for (final candidate in candidates.take(20)) {
        alerts[id++] = (
          at: candidate.at,
          body: candidate.body,
        );

        plannedTimes[candidate.key] =
            candidate.at.toIso8601String();
      }

      await reminders.updateGeneralRainAlerts(alerts);

      if (!ref.mounted ||
          version != _generalRainVersion ||
          !state.weatherAlerts ||
          _weatherSuspended) {
        return;
      }

      storage.write(
        'generalRainAlertTimes',
        plannedTimes,
      );
    } catch (error) {
      debugPrint('General rain alert error: $error');
    }
  }

  Future<List<DayForecast>> _forecastFor(String city) {
    final key = city.trim().toLowerCase();
    final now = DateTime.now();
    final cached = _forecastCache[key];

    if (cached != null &&
        now.difference(cached.fetchedAt) <
            const Duration(minutes: 15)) {
      return cached.forecast;
    }

    final forecast = _weatherService.fetchForecast(city);

    _forecastCache[key] = (
      fetchedAt: now,
      forecast: forecast,
    );

    return forecast;
  }

  bool _isWeatherSensitive(CleaningShift shift) {
    final description = '${shift.room} ${shift.task}';

    return RegExp(
      r'\b(balcony|terrace|garden|patio|outdoor|outdoors|laundry|clothesline|balcone|terrazzo|giardino|bucato|stendere)\b',
      caseSensitive: false,
    ).hasMatch(description);
  }

  Future<void> _checkWeatherReminders(int version) async {
    try {
      final groups = ref.read(homeGroupsProvider).groups;
      final schedules = ref.read(weeklyScheduleProvider);
      final storage = ref.read(storageProvider);

      final saved = storage.read('weatherAlertKeys');

      final notified = <String>{
        if (saved is List) ...saved.whereType<String>(),
      };

      final newKeys = <String>{};
      final warnings = <String>[];

      const weekdays = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];

      for (final group in groups) {
        if (!ref.mounted ||
            version != _weatherCheckVersion ||
            !state.weatherAlerts ||
            _weatherSuspended) {
          return;
        }

        final city = group.location.trim();
        final schedule = schedules[group];

        if (city.isEmpty || schedule == null) continue;

        final hasOutdoorTasks = schedule.values
            .expand((shifts) => shifts)
            .any((shift) =>
                !shift.isCompleted &&
                _isAssignedToCurrentUser(shift) &&
                _isWeatherSensitive(shift));

        if (!hasOutdoorTasks) continue;

        List<DayForecast> forecast;

        try {
          forecast = await _forecastFor(city);
        } catch (error) {
          debugPrint('Weather reminder unavailable: $error');
          continue;
        }

        if (!ref.mounted ||
            version != _weatherCheckVersion ||
            !state.weatherAlerts ||
            _weatherSuspended) {
          return;
        }

        for (final day in forecast) {
          if (!day.hasRain) continue;

          final weekday = weekdays[day.date.weekday - 1];
          final shifts = schedule[weekday] ?? const <CleaningShift>[];

          for (final shift in shifts) {
            if (shift.isCompleted ||
                !_isAssignedToCurrentUser(shift) ||
                !_isWeatherSensitive(shift)) {
              continue;
            }

            final date =
                day.date.toIso8601String().substring(0, 10);

            final key =
                '$date|${group.id}|${shift.room}|${shift.task}';

            if (notified.contains(key) ||
                !newKeys.add(key)) {
              continue;
            }

            warnings.add(
              '$weekday ${day.date.day}/${day.date.month}: '
              '${shift.task} ($city)',
            );
          }
        }
      }

      if (!ref.mounted ||
          version != _weatherCheckVersion ||
          !state.weatherAlerts ||
          _weatherSuspended ||
          warnings.isEmpty) {
        return;
      }

      await ref.read(reminderServiceProvider).showNow(
        id: ReminderService.weatherId,
        title: 'HouseDuties - Rain forecast',
        body: 'Rain expected. Consider rescheduling: '
            '${warnings.join('; ')}.',
      );

      if (!ref.mounted) return;

      final keys = [...notified, ...newKeys];

      storage.write(
        'weatherAlertKeys',
        keys.reversed.take(100).toList().reversed.toList(),
      );

      debugPrint('HouseDuties weather warning: $warnings');
    } catch (error) {
      debugPrint('Weather reminder error: $error');
    }
  }

  @override
  ReminderSettings build() {
    final storage = ref.watch(storageProvider);

    listenSelf(
      (previous, next) => storage.write('reminderSettings', next.toJson()),
    );

    final saved = storage.read('reminderSettings');
    if (saved is Map<String, dynamic>) {
      return ReminderSettings.fromJson(saved);
    }

    return const ReminderSettings();
  }

  Future<bool> setReminder(
    bool on, {
    required String title,
    required String body,
    required String confirmation,
  }) async {
    final reminders = ref.read(reminderServiceProvider);

    if (on) {
      if (!await reminders.requestPermission()) {
        return false;
      }

      await reminders.scheduleDaily(
        title: title,
        body: body,
      );

      await reminders.showNow(
        title: title,
        body: confirmation,
      );
    } else {
      await reminders.cancel();
    }

    state = state.copyWith(reminder: on);
    await refreshWeeklyCleaningReminders();
    return true;
  }

  Future<void> refreshWeeklyCleaningReminders() async {
    final weatherVersion = ++_weatherCheckVersion;

    if (state.weatherAlerts && !_weatherSuspended) {
      unawaited(_checkWeatherReminders(weatherVersion));
    }
    final reminders = ref.read(reminderServiceProvider);

    if (!state.reminder) {
      await reminders.updateWeeklyReminders({});
      return;
    }

    final groups = ref.read(homeGroupsProvider).groups;
    final schedules = ref.read(weeklyScheduleProvider);

    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    final messages = <int, String>{};

    for (var index = 0; index < weekdays.length; index++) {
      final tasks = <String>[];

      for (final group in groups) {
        final shifts =
            schedules[group]?[weekdays[index]] ?? const <CleaningShift>[];

        for (final shift in shifts) {
          if (shift.isCompleted || !_isAssignedToCurrentUser(shift)) {
            continue;
          }

          tasks.add(
            '${shift.task} (${shift.room}, ${group.name})',
          );
        }
      }

      if (tasks.isNotEmpty) {
        messages[index + 1] =
            'Your cleaning tasks: ${tasks.join(', ')}';
      }
    }

    await reminders.updateWeeklyReminders(messages);
  }
}

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
  ReminderSettingsNotifier.new,
);

*/














import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'notifications.dart';
import 'storage.dart';
import 'sync_service.dart';
import 'weather_api.dart';

// Alias di tipo per evitare generic annidati
typedef RoomTasksMap = Map<String, List<CleaningTask>>;
typedef GroupTasksMap = Map<HomeGroup, RoomTasksMap>;
typedef GroupShoppingMap = Map<HomeGroup, List<ShoppingItem>>;
typedef WeeklyShiftsMap = Map<String, List<CleaningShift>>;
typedef GroupScheduleMap = Map<HomeGroup, WeeklyShiftsMap>;
typedef GroupMembersMap = Map<String, List<GroupMember>>;

// LAB 5 - Storage provider
final storageProvider = Provider<AppStorage>((ref) {
  throw UnimplementedError('storageProvider is set in main()');
});

// Firestore sync service provider
final syncServiceProvider = Provider<GroupSyncService>((ref) {
  return GroupSyncService();
});

// Current authenticated user info injected per session
final currentUserIdProvider = Provider<String>((ref) {
  throw UnimplementedError('currentUserIdProvider is set in main()');
});

final currentUserDisplayNameProvider = Provider<String>((ref) {
  return '';
});

// LAB 5 - Notifications service
final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(),
);

// GROUP MEMBER MODEL
class GroupMember {
  final String uid;
  final String name;

  const GroupMember({
    required this.uid,
    required this.name,
  });

  String get displayName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? 'Member ($uid)' : trimmed;
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'name': name,
    };
  }

  factory GroupMember.fromJson(Map<String, dynamic> json) {
    return GroupMember(
      uid: json['uid'] as String? ?? '',
      name: json['name'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GroupMember &&
        other.uid == uid &&
        other.name == name;
  }

  @override
  int get hashCode => Object.hash(uid, name);
}

// HOME GROUP MODEL
class HomeGroup {
  final String id;
  final String name;
  final String location;

  const HomeGroup({
    this.id = '',
    required this.name,
    required this.location,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HomeGroup || runtimeType != other.runtimeType) {
      return false;
    }
    if (id.isNotEmpty && other.id.isNotEmpty) {
      return id == other.id;
    }
    return name == other.name && location == other.location;
  }

  @override
  int get hashCode {
    if (id.isNotEmpty) return id.hashCode;
    return Object.hash(name, location);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'location': location,
    };
  }

  factory HomeGroup.fromJson(Map<String, dynamic> json) {
    return HomeGroup(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      location: json['location'] as String? ?? '',
    );
  }
}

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

// HOME GROUPS NOTIFIER (sincronizzato con Firestore)
class HomeGroupsNotifier extends Notifier<HomeGroupsState> {
  StreamSubscription<List<HomeGroup>>? _sub;

  @override
  HomeGroupsState build() {
    final storage = ref.watch(storageProvider);
    final sync = ref.watch(syncServiceProvider);
    final uid = ref.watch(currentUserIdProvider);

    listenSelf(
      (previous, next) => storage.write('homeGroups', next.toJson()),
    );

    _sub?.cancel();
    _sub = sync.watchGroupsForUser(uid).listen((groups) {
      final currentActive = state.activeGroup;
      HomeGroup? nextActive;

      if (currentActive != null) {
        for (final g in groups) {
          if (g.id == currentActive.id) {
            nextActive = g;
            break;
          }
        }
      }

      nextActive ??= groups.isNotEmpty ? groups.first : null;

      final sameGroups = state.groups.length == groups.length &&
          [
            for (int i = 0; i < groups.length; i++)
              state.groups[i].id == groups[i].id &&
                  state.groups[i].name == groups[i].name &&
                  state.groups[i].location == groups[i].location,
          ].every((same) => same);

      final sameActive = state.activeGroup?.id == nextActive?.id &&
          state.activeGroup?.name == nextActive?.name &&
          state.activeGroup?.location == nextActive?.location;

      if (sameGroups && sameActive) {
        return;
      }

      state = HomeGroupsState(
        groups: groups,
        activeGroup: nextActive,
      );
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    final saved = storage.read('homeGroups');
    if (saved is Map<String, dynamic>) {
      return HomeGroupsState.fromJson(saved);
    }

    return const HomeGroupsState(
      groups: [],
      activeGroup: null,
    );
  }

  Future<void> addGroup(String name, String location) async {
    final groupName = name.trim();
    final groupLocation = location.trim();
    if (groupName.isEmpty || groupLocation.isEmpty) return;

    final uid = ref.read(currentUserIdProvider);
    final profileName = ref.read(accountProfileProvider).name;
    final displayName = profileName.isNotEmpty
        ? profileName
        : ref.read(currentUserDisplayNameProvider);

    final created = await ref.read(syncServiceProvider).createGroup(
          uid: uid,
          name: groupName,
          location: groupLocation,
          creatorDisplayName: displayName,
        );

    final updatedGroups = [
      for (final g in state.groups)
        if (g.id != created.id) g,
      created,
    ];

    state = HomeGroupsState(
      groups: updatedGroups,
      activeGroup: created,
    );
  }

  Future<bool> joinGroup(String groupId) async {
    final uid = ref.read(currentUserIdProvider);
    final profileName = ref.read(accountProfileProvider).name;
    final displayName = profileName.isNotEmpty
        ? profileName
        : ref.read(currentUserDisplayNameProvider);

    final ok = await ref.read(syncServiceProvider).joinGroupById(
          groupId: groupId,
          uid: uid,
          displayName: displayName,
        );

    if (ok) {
      final trimmedId = groupId.trim();
      HomeGroup? matchedGroup;
      for (final g in state.groups) {
        if (g.id == trimmedId) {
          matchedGroup = g;
          break;
        }
      }

      state = HomeGroupsState(
        groups: state.groups,
        activeGroup: matchedGroup ??
            HomeGroup(
              id: trimmedId,
              name: '',
              location: '',
            ),
      );
    }

    return ok;
  }

  void selectGroup(HomeGroup group) {
    state = HomeGroupsState(
      groups: state.groups,
      activeGroup: group,
    );
  }

  Future<void> updateGroup(
    HomeGroup group, {
    required String name,
    required String location,
  }) async {
    final groupName = name.trim();
    final groupLocation = location.trim();
    if (groupName.isEmpty || groupLocation.isEmpty || group.id.isEmpty) {
      return;
    }

    await ref.read(syncServiceProvider).updateGroup(
          groupId: group.id,
          name: groupName,
          location: groupLocation,
        );

    final updatedGroup = HomeGroup(
      id: group.id,
      name: groupName,
      location: groupLocation,
    );

    final updatedGroups = [
      for (final g in state.groups)
        if (g.id == group.id) updatedGroup else g,
    ];

    state = HomeGroupsState(
      groups: updatedGroups,
      activeGroup:
          state.activeGroup?.id == group.id ? updatedGroup : state.activeGroup,
    );
  }

  Future<void> deleteGroup(HomeGroup group) async {
    if (group.id.isEmpty) return;

    await ref.read(syncServiceProvider).deleteGroup(group.id);

    final remainingGroups =
        state.groups.where((g) => g.id != group.id).toList();

    final nextActive = state.activeGroup?.id == group.id
        ? (remainingGroups.isNotEmpty ? remainingGroups.first : null)
        : state.activeGroup;

    state = HomeGroupsState(
      groups: remainingGroups,
      activeGroup: nextActive,
    );
  }
}

final homeGroupsProvider =
    NotifierProvider<HomeGroupsNotifier, HomeGroupsState>(
  HomeGroupsNotifier.new,
);

// CLEANING TASK MODEL
class CleaningTask {
  final String name;
  final bool isCompleted;

  const CleaningTask({
    required this.name,
    this.isCompleted = false,
  });

  CleaningTask copyWith({
    String? name,
    bool? isCompleted,
  }) {
    return CleaningTask(
      name: name ?? this.name,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'isCompleted': isCompleted,
    };
  }

  factory CleaningTask.fromJson(Map<String, dynamic> json) {
    return CleaningTask(
      name: json['name'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}

RoomTasksMap initialCleaningTasks() {
  return {
    'Kitchen': [
      const CleaningTask(name: 'Wash the dishes'),
      const CleaningTask(name: 'Clean the stove'),
      const CleaningTask(name: 'Take out the trash'),
    ],
    'Bathroom': [
      const CleaningTask(name: 'Clean the sink'),
      const CleaningTask(name: 'Clean the shower'),
      const CleaningTask(name: 'Clean the toilet'),
    ],
    'Living Room': [
      const CleaningTask(name: 'Vacuum the floor'),
      const CleaningTask(name: 'Dust the furniture'),
      const CleaningTask(name: 'Tidy up the room'),
    ],
  };
}

// CLEANING TASKS NOTIFIER (sincronizzato per tutti i gruppi dell'utente)
class CleaningTasksNotifier extends Notifier<GroupTasksMap> {
  bool _roomsEqual(RoomTasksMap a, RoomTasksMap b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final otherTasks = b[entry.key];
      if (otherTasks == null || otherTasks.length != entry.value.length) {
        return false;
      }
      for (int i = 0; i < entry.value.length; i++) {
        if (entry.value[i].name != otherTasks[i].name ||
            entry.value[i].isCompleted != otherTasks[i].isCompleted) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  GroupTasksMap build() {
    ref.watch(homeGroupsProvider.select((value) {
      final ids = value.groups
          .map((group) => group.id)
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();

      return ids.join(',');
    }));

    final groups = ref.read(homeGroupsProvider).groups;
    final sync = ref.watch(syncServiceProvider);

    final subscriptions = <StreamSubscription<RoomTasksMap>>[];
    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final sub = sync.watchCleaningTasks(group.id).listen(
        (rooms) {
          if (disposed) return;

          final currentRooms = state[group];
          if (currentRooms != null && _roomsEqual(currentRooms, rooms)) {
            return;
          }

          state = {
            ...state,
            group: rooms,
          };
        },
        onError: (Object error, StackTrace stackTrace) {
          if (disposed) return;
          debugPrint('Cleaning tasks sync error: $error');
        },
      );

      subscriptions.add(sub);
    }

    ref.onDispose(() {
      disposed = true;
      for (final sub in subscriptions) {
        unawaited(sub.cancel());
      }
    });

    return {};
  }

  RoomTasksMap roomsFor(HomeGroup group) {
    for (final entry in state.entries) {
      if (entry.key.id == group.id) {
        return entry.value;
      }
    }
    return {};
  }

  Future<bool> addRoom(HomeGroup group, String roomName) async {
    final name = roomName.trim();
    if (name.isEmpty || group.id.isEmpty) return false;

    final rooms = roomsFor(group);
    final alreadyExists = rooms.keys.any(
      (room) => room.toLowerCase() == name.toLowerCase(),
    );
    if (alreadyExists) return false;

    final updated = {
      ...rooms,
      name: <CleaningTask>[],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
    return true;
  }

  Future<void> addTask(
    HomeGroup group,
    String roomName,
    String taskName,
  ) async {
    final name = taskName.trim();
    if (name.isEmpty || group.id.isEmpty) return;

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];
    if (tasks == null) return;

    final updated = {
      ...rooms,
      roomName: [
        ...tasks,
        CleaningTask(name: name),
      ],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }

  Future<void> setTaskCompleted(
    HomeGroup group,
    String roomName,
    int taskIndex,
    bool isCompleted,
  ) async {
    if (group.id.isEmpty) return;

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];
    if (tasks == null || taskIndex < 0 || taskIndex >= tasks.length) {
      return;
    }

    final updatedTasks = List<CleaningTask>.from(tasks);
    updatedTasks[taskIndex] = tasks[taskIndex].copyWith(
      isCompleted: isCompleted,
    );

    final updated = {
      ...rooms,
      roomName: updatedTasks,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }

  Future<void> deleteTask(
    HomeGroup group,
    String roomName,
    int taskIndex,
  ) async {
    if (group.id.isEmpty) return;

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];
    if (tasks == null || taskIndex < 0 || taskIndex >= tasks.length) {
      return;
    }

    final updatedTasks = List<CleaningTask>.from(tasks)
      ..removeAt(taskIndex);

    final updated = {
      ...rooms,
      roomName: updatedTasks,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }

  Future<bool> renameRoom(
    HomeGroup group,
    String oldRoomName,
    String newRoomName,
  ) async {
    final trimmed = newRoomName.trim();
    if (trimmed.isEmpty || group.id.isEmpty) return false;
    if (trimmed == oldRoomName) return true;

    final rooms = roomsFor(group);
    if (!rooms.containsKey(oldRoomName)) return false;

    final alreadyExists = rooms.keys.any(
      (room) =>
          room != oldRoomName &&
          room.toLowerCase() == trimmed.toLowerCase(),
    );
    if (alreadyExists) return false;

    final updated = <String, List<CleaningTask>>{
      for (final entry in rooms.entries)
        if (entry.key == oldRoomName)
          trimmed: entry.value
        else
          entry.key: entry.value,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
    return true;
  }

  Future<void> deleteRoom(
    HomeGroup group,
    String roomName,
  ) async {
    if (group.id.isEmpty) return;

    final rooms = roomsFor(group);
    if (!rooms.containsKey(roomName)) return;

    final updated = <String, List<CleaningTask>>{
      for (final entry in rooms.entries)
        if (entry.key != roomName) entry.key: entry.value,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateCleaningTasks(
          group.id,
          updated,
        );
  }
}

final cleaningTasksProvider =
    NotifierProvider<CleaningTasksNotifier, GroupTasksMap>(
  CleaningTasksNotifier.new,
);

// SHOPPING ITEM MODEL
class ShoppingItem {
  final String name;
  final int quantity;
  final bool isBought;

  const ShoppingItem({
    required this.name,
    this.quantity = 1,
    this.isBought = false,
  });

  ShoppingItem copyWith({
    String? name,
    int? quantity,
    bool? isBought,
  }) {
    return ShoppingItem(
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      isBought: isBought ?? this.isBought,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'quantity': quantity,
      'isBought': isBought,
    };
  }

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    final rawQty = json['quantity'];
    final parsedQty = rawQty is int
        ? rawQty
        : int.tryParse(rawQty?.toString() ?? '') ?? 1;

    return ShoppingItem(
      name: json['name'] as String? ?? '',
      quantity: parsedQty < 1 ? 1 : parsedQty,
      isBought: json['isBought'] as bool? ?? false,
    );
  }
}

List<ShoppingItem> initialShoppingItems() {
  return [
    const ShoppingItem(name: 'Dish soap'),
    const ShoppingItem(name: 'Sponges'),
    const ShoppingItem(name: 'Trash bags'),
    const ShoppingItem(name: 'Bathroom cleaner'),
    const ShoppingItem(name: 'Laundry detergent'),
  ];
}

// SHOPPING LIST NOTIFIER (sincronizzato per tutti i gruppi dell'utente)
class ShoppingListNotifier extends Notifier<GroupShoppingMap> {
  @override
  GroupShoppingMap build() {
    ref.watch(homeGroupsProvider.select((value) {
      final ids = value.groups
          .map((group) => group.id)
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();

      return ids.join(',');
    }));

    final groups = ref.read(homeGroupsProvider).groups;
    final sync = ref.watch(syncServiceProvider);

    final subscriptions = <StreamSubscription<List<ShoppingItem>>>[];
    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final sub = sync.watchShoppingList(group.id).listen(
        (items) {
          if (disposed) return;

          state = {
            ...state,
            group: items,
          };
        },
        onError: (Object error, StackTrace stackTrace) {
          if (disposed) return;
          debugPrint('Shopping list sync error: $error');
        },
      );

      subscriptions.add(sub);
    }

    ref.onDispose(() {
      disposed = true;
      for (final sub in subscriptions) {
        unawaited(sub.cancel());
      }
    });

    return {};
  }

  List<ShoppingItem> itemsFor(HomeGroup group) {
    for (final entry in state.entries) {
      if (entry.key.id == group.id) {
        return entry.value;
      }
    }
    return [];
  }

  Future<void> addItem(
    HomeGroup group,
    String itemName, {
    int quantity = 1,
  }) async {
    final name = itemName.trim();
    if (name.isEmpty || group.id.isEmpty) return;

    final safeQty = quantity < 1 ? 1 : quantity;

    final updated = [
      ...itemsFor(group),
      ShoppingItem(name: name, quantity: safeQty),
    ];

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> updateItem(
    HomeGroup group,
    int itemIndex,
    String newName,
    int newQuantity,
  ) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final safeQty = newQuantity < 1 ? 1 : newQuantity;

    final updated = List<ShoppingItem>.from(items);
    updated[itemIndex] = items[itemIndex].copyWith(
      name: trimmed,
      quantity: safeQty,
    );

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> renameItem(
    HomeGroup group,
    int itemIndex,
    String newName,
  ) async {
    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    await updateItem(
      group,
      itemIndex,
      newName,
      items[itemIndex].quantity,
    );
  }

  Future<void> removeItem(HomeGroup group, int itemIndex) async {
    if (group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items)..removeAt(itemIndex);

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }

  Future<void> setItemBought(
    HomeGroup group,
    int itemIndex,
    bool isBought,
  ) async {
    if (group.id.isEmpty) return;

    final items = itemsFor(group);
    if (itemIndex < 0 || itemIndex >= items.length) return;

    final updated = List<ShoppingItem>.from(items);
    updated[itemIndex] = items[itemIndex].copyWith(isBought: isBought);

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateShoppingList(
          group.id,
          updated,
        );
  }
}

final shoppingListProvider =
    NotifierProvider<ShoppingListNotifier, GroupShoppingMap>(
  ShoppingListNotifier.new,
);

// WEEKLY SCHEDULE MODEL
class CleaningShift {
  final String task;
  final String room;
  final String assignedTo;
  final String assignedToUid;
  final bool isCompleted;

  const CleaningShift({
    required this.task,
    required this.room,
    required this.assignedTo,
    this.assignedToUid = '',
    this.isCompleted = false,
  });

  CleaningShift copyWith({
    String? task,
    String? room,
    String? assignedTo,
    String? assignedToUid,
    bool? isCompleted,
  }) {
    return CleaningShift(
      task: task ?? this.task,
      room: room ?? this.room,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedToUid: assignedToUid ?? this.assignedToUid,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'task': task,
      'room': room,
      'assignedTo': assignedTo,
      'assignedToUid': assignedToUid,
      'isCompleted': isCompleted,
    };
  }

  factory CleaningShift.fromJson(Map<String, dynamic> json) {
    return CleaningShift(
      task: json['task'] as String? ?? '',
      room: json['room'] as String? ?? '',
      assignedTo: json['assignedTo'] as String? ?? '',
      assignedToUid: json['assignedToUid'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}

WeeklyShiftsMap initialWeeklySchedule() {
  return {
    'Monday': [],
    'Tuesday': [],
    'Wednesday': [],
    'Thursday': [],
    'Friday': [],
    'Saturday': [],
    'Sunday': [],
  };
}

// WEEKLY SCHEDULE NOTIFIER (sincronizzato per gruppo attivo + reset settimanale)
class WeeklyScheduleNotifier extends Notifier<GroupScheduleMap> {
  static String currentWeekKey([DateTime? now]) {
    final current = now ?? DateTime.now();
    final monday = DateTime(
      current.year,
      current.month,
      current.day,
    ).subtract(Duration(days: current.weekday - 1));

    final y = monday.year.toString().padLeft(4, '0');
    final m = monday.month.toString().padLeft(2, '0');
    final d = monday.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  final Set<String> _resettingGroups = <String>{};

  bool _scheduleHasCompletedShifts(WeeklyShiftsMap schedule) {
    for (final shifts in schedule.values) {
      for (final shift in shifts) {
        if (shift.isCompleted) return true;
      }
    }
    return false;
  }

  WeeklyShiftsMap _resetCompletedShifts(WeeklyShiftsMap schedule) {
    return {
      for (final entry in schedule.entries)
        entry.key: [
          for (final shift in entry.value)
            shift.copyWith(isCompleted: false),
        ],
    };
  }

  Future<void> _maybeResetForNewWeek(
    HomeGroup group,
    WeeklyShiftsMap schedule,
  ) async {
    if (group.id.isEmpty) return;

    final storage = ref.read(storageProvider);
    final weekKey = currentWeekKey();
    final storageKey = 'weeklyScheduleLastWeek_${group.id}';
    final lastWeek = storage.read(storageKey) as String?;

    if (lastWeek == null) {
      await storage.write(storageKey, weekKey);
      return;
    }

    if (lastWeek == weekKey) {
      return;
    }

    await storage.write(storageKey, weekKey);

    if (!_scheduleHasCompletedShifts(schedule)) {
      return;
    }

    if (_resettingGroups.contains(group.id)) {
      return;
    }

    _resettingGroups.add(group.id);
    try {
      final resetSchedule = _resetCompletedShifts(schedule);
      state = {
        ...state,
        group: resetSchedule,
      };
      await ref.read(syncServiceProvider).updateWeeklySchedule(
            group.id,
            resetSchedule,
          );
    } finally {
      _resettingGroups.remove(group.id);
    }
  }

  Future<void> checkWeekRollover() async {
    final groups = ref.read(homeGroupsProvider).groups;
    for (final group in groups) {
      if (group.id.isEmpty) continue;
      final currentSchedule = state[group];
      if (currentSchedule != null) {
        await _maybeResetForNewWeek(group, currentSchedule);
      } else {
        final storage = ref.read(storageProvider);
        await storage.write(
          'weeklyScheduleLastWeek_${group.id}',
          currentWeekKey(),
        );
      }
    }
  }

  @override
  GroupScheduleMap build() {
    ref.watch(homeGroupsProvider.select((value) {
      final ids = value.groups
          .map((group) => group.id)
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();

      return ids.join(',');
    }));

    final groups = ref.read(homeGroupsProvider).groups;
    final sync = ref.watch(syncServiceProvider);

    final subscriptions =
        <StreamSubscription<WeeklyShiftsMap>>[];

    var disposed = false;

    for (final group in groups) {
      if (group.id.isEmpty) continue;

      final subscription =
          sync.watchWeeklySchedule(group.id).listen(
        (schedule) {
          if (disposed) return;

          state = {
            ...state,
            group: schedule,
          };

          unawaited(_maybeResetForNewWeek(group, schedule));
        },
        onError: (Object error, StackTrace stackTrace) {
          if (disposed) return;
          debugPrint('Weekly schedule sync error: $error');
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

    return {};
  }

  WeeklyShiftsMap shiftsFor(HomeGroup group) {
    return state[group] ?? initialWeeklySchedule();
  }

  Future<void> addShift(
    HomeGroup group,
    String day,
    CleaningShift shift,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null) return;

    final updated = {
      ...schedule,
      day: [...shifts, shift],
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

  Future<void> setShiftCompleted(
    HomeGroup group,
    String day,
    int shiftIndex,
    bool isCompleted,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts);
    updatedShifts[shiftIndex] = shifts[shiftIndex].copyWith(
      isCompleted: isCompleted,
    );

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

  Future<void> updateShift(
    HomeGroup group,
    String day,
    int shiftIndex,
    CleaningShift updatedShift,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts);
    updatedShifts[shiftIndex] = updatedShift;

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }

  Future<void> deleteShift(
    HomeGroup group,
    String day,
    int shiftIndex,
  ) async {
    if (group.id.isEmpty) return;

    final schedule = shiftsFor(group);
    final shifts = schedule[day];
    if (shifts == null || shiftIndex < 0 || shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts)
      ..removeAt(shiftIndex);

    final updated = {
      ...schedule,
      day: updatedShifts,
    };

    state = {
      ...state,
      group: updated,
    };

    await ref.read(syncServiceProvider).updateWeeklySchedule(
          group.id,
          updated,
        );
  }
}

final weeklyScheduleProvider =
    NotifierProvider<WeeklyScheduleNotifier, GroupScheduleMap>(
  WeeklyScheduleNotifier.new,
);

// GROUP MEMBERS (sincronizzati per gruppo attivo)
class GroupMembersNotifier extends Notifier<GroupMembersMap> {
  StreamSubscription<List<GroupMember>>? _sub;

  @override
  GroupMembersMap build() {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final sync = ref.watch(syncServiceProvider);

    _sub?.cancel();

    if (activeGroup == null || activeGroup.id.isEmpty) {
      return {};
    }

    _sub = sync.watchMembers(activeGroup.id).listen((members) {
      state = {
        ...state,
        activeGroup.id: members,
      };
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

    return {};
  }

  Future<bool> addMember(HomeGroup group, String memberName) async {
    final name = memberName.trim();
    if (name.isEmpty || group.id.isEmpty) return false;

    final current = state[group.id] ?? const <GroupMember>[];
    if (current.any(
      (member) => member.name.trim().toLowerCase() == name.toLowerCase(),
    )) {
      return false;
    }

    final memberUid = 'local_${DateTime.now().millisecondsSinceEpoch}';
    final updated = [...current, GroupMember(uid: memberUid, name: name)];

    state = {
      ...state,
      group.id: updated,
    };

    await ref.read(syncServiceProvider).upsertMember(
          groupId: group.id,
          uid: memberUid,
          displayName: name,
          includeInMemberUids: false,
        );
    return true;
  }

  Future<void> removeMember(HomeGroup group, GroupMember member) async {
    if (group.id.isEmpty || member.uid.isEmpty) return;

    final current = state[group.id] ?? const <GroupMember>[];
    final updated =
        current.where((item) => item.uid != member.uid).toList();

    state = {
      ...state,
      group.id: updated,
    };

    await ref.read(syncServiceProvider).removeMemberFromGroup(
          groupId: group.id,
          uid: member.uid,
          displayName: member.name,
        );
  }
}

final groupMembersProvider =
    NotifierProvider<GroupMembersNotifier, GroupMembersMap>(
  GroupMembersNotifier.new,
);

// ACCOUNT PROFILE
class AccountProfile {
  final String name;
  final String email;

  const AccountProfile({
    this.name = '',
    this.email = '',
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'email': email,
    };
  }

  factory AccountProfile.fromJson(Map<String, dynamic> json) {
    return AccountProfile(
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
    );
  }
}

class AccountProfileNotifier extends Notifier<AccountProfile> {
  @override
  AccountProfile build() {
    final storage = ref.watch(storageProvider);

    listenSelf((previous, next) {
      storage.write('accountProfile', next.toJson());
    });

    final saved = storage.read('accountProfile');
    if (saved is Map<String, dynamic>) {
      return AccountProfile.fromJson(saved);
    }

    return const AccountProfile();
  }

  void updateProfile(String name, String email) {
    state = AccountProfile(
      name: name.trim(),
      email: email.trim(),
    );
  }
}

final accountProfileProvider =
    NotifierProvider<AccountProfileNotifier, AccountProfile>(
  AccountProfileNotifier.new,
);

// DAILY REMINDER SETTINGS
class ReminderSettings {
  final bool reminder;
  final bool weatherAlerts;

  const ReminderSettings({
    this.reminder = false,
    this.weatherAlerts = false,
  });

  ReminderSettings copyWith({
    bool? reminder,
    bool? weatherAlerts,
  }) {
    return ReminderSettings(
      reminder: reminder ?? this.reminder,
      weatherAlerts: weatherAlerts ?? this.weatherAlerts,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'reminder': reminder,
      'weatherAlerts': weatherAlerts,
    };
  }

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    return ReminderSettings(
      reminder: json['reminder'] as bool? ?? false,
      weatherAlerts: json['weatherAlerts'] as bool? ??
          json['reminder'] as bool? ??
          false,
    );
  }
}

class ReminderSettingsNotifier extends Notifier<ReminderSettings> {
  final _weatherService = WeatherService();

  final _forecastCache = <
      String,
      ({DateTime fetchedAt, Future<List<DayForecast>> forecast})
  >{};

  int _weatherCheckVersion = 0;
  int _generalRainVersion = 0;
  bool _weatherSuspended = false;

  bool _isAssignedToCurrentUser(CleaningShift shift) {
    final currentUid = ref.read(currentUserIdProvider).trim();
    if (shift.assignedToUid.trim().isNotEmpty) {
      return currentUid.isNotEmpty &&
          shift.assignedToUid.trim() == currentUid;
    }

    final profileName =
        ref.read(accountProfileProvider).name.trim().toLowerCase();
    return profileName.isNotEmpty &&
        shift.assignedTo.trim().toLowerCase() == profileName;
  }

  Future<bool> setWeatherAlerts(bool on) async {
    final reminders = ref.read(reminderServiceProvider);

    if (on && !await reminders.requestPermission()) {
      return false;
    }

    if (!ref.mounted) return false;

    state = state.copyWith(weatherAlerts: on);

    if (on) {
      _weatherSuspended = false;

      unawaited(refreshGeneralRainAlerts());
      unawaited(_checkWeatherReminders(++_weatherCheckVersion));
    } else {
      ++_generalRainVersion;
      ++_weatherCheckVersion;

      await reminders.cancelGeneralRainAlerts();
    }

    return true;
  }

  Future<void> stopWeatherAlertsForSession() async {
    _weatherSuspended = true;
    ++_generalRainVersion;
    ++_weatherCheckVersion;

    await ref.read(reminderServiceProvider)
        .cancelGeneralRainAlerts();
  }

  void refreshWeatherAlerts() {
    if (!state.weatherAlerts || _weatherSuspended) return;

    unawaited(refreshGeneralRainAlerts());
    unawaited(_checkWeatherReminders(++_weatherCheckVersion));
  }

  void resumeWeatherAlertsForSession() {
    _weatherSuspended = false;
    refreshWeatherAlerts();
  }

  Future<void> refreshGeneralRainAlerts() async {
    final version = ++_generalRainVersion;

    if (!state.weatherAlerts || _weatherSuspended) return;

    try {
      final groups = ref.read(homeGroupsProvider).groups;
      final storage = ref.read(storageProvider);
      final reminders = ref.read(reminderServiceProvider);

      final cities = <String, String>{};

      for (final group in groups) {
        final city = group.location.trim();

        if (group.id.isNotEmpty && city.isNotEmpty) {
          cities[city.toLowerCase()] = city;
        }
      }

      final saved = storage.read('generalRainAlertTimes');

      final previousTimes = <String, String>{
        if (saved is Map)
          for (final entry in saved.entries)
            if (entry.key is String && entry.value is String)
              entry.key as String: entry.value as String,
      };

      final plannedTimes = <String, String>{};

      final candidates = <
          ({String key, DateTime at, String body})
      >[];

      for (final city in cities.values) {
        final forecast = await _forecastFor(city);

        if (!ref.mounted ||
            version != _generalRainVersion ||
            !state.weatherAlerts ||
            _weatherSuspended) {
          return;
        }

        for (final day in forecast) {
          final rain = day.firstRainAtUtc;
          final now = DateTime.now().toUtc();

          if (!day.hasRain ||
              rain == null ||
              !rain.isAfter(now)) {
            continue;
          }

          final date =
              day.date.toIso8601String().substring(0, 10);

          final key = '${city.toLowerCase()}|$date';

          final previousTime = DateTime.tryParse(
            previousTimes[key] ?? '',
          );

          if (previousTime != null &&
              !previousTime.isAfter(now)) {
            plannedTimes[key] =
                previousTime.toIso8601String();
            continue;
          }

          var at = rain.subtract(
            const Duration(hours: 1),
          );

          if (!at.isAfter(now)) {
            at = previousTime ??
                now.add(const Duration(seconds: 10));
          }

          candidates.add((
            key: key,
            at: at,
            body: 'Rain expected in $city on '
                '${day.date.day}/${day.date.month}. '
                'Remember to bring your laundry inside '
                'and close the windows!',
          ));
        }
      }

      if (!ref.mounted ||
          version != _generalRainVersion ||
          !state.weatherAlerts ||
          _weatherSuspended) {
        return;
      }

      candidates.sort((a, b) => a.at.compareTo(b.at));

      final alerts = <
          int,
          ({DateTime at, String body})
      >{};

      var id = 200;

      for (final candidate in candidates.take(20)) {
        alerts[id++] = (
          at: candidate.at,
          body: candidate.body,
        );

        plannedTimes[candidate.key] =
            candidate.at.toIso8601String();
      }

      await reminders.updateGeneralRainAlerts(alerts);

      if (!ref.mounted ||
          version != _generalRainVersion ||
          !state.weatherAlerts ||
          _weatherSuspended) {
        return;
      }

      storage.write(
        'generalRainAlertTimes',
        plannedTimes,
      );
    } catch (error) {
      debugPrint('General rain alert error: $error');
    }
  }

  Future<List<DayForecast>> _forecastFor(String city) {
    final key = city.trim().toLowerCase();
    final now = DateTime.now();
    final cached = _forecastCache[key];

    if (cached != null &&
        now.difference(cached.fetchedAt) <
            const Duration(minutes: 15)) {
      return cached.forecast;
    }

    final forecast = _weatherService.fetchForecast(city);

    _forecastCache[key] = (
      fetchedAt: now,
      forecast: forecast,
    );

    return forecast;
  }

  bool _isWeatherSensitive(CleaningShift shift) {
    final description = '${shift.room} ${shift.task}';

    return RegExp(
      r'\b(balcony|terrace|garden|patio|outdoor|outdoors|laundry|clothesline|balcone|terrazzo|giardino|bucato|stendere)\b',
      caseSensitive: false,
    ).hasMatch(description);
  }

  Future<void> _checkWeatherReminders(int version) async {
    try {
      final groups = ref.read(homeGroupsProvider).groups;
      final schedules = ref.read(weeklyScheduleProvider);
      final storage = ref.read(storageProvider);

      final saved = storage.read('weatherAlertKeys');

      final notified = <String>{
        if (saved is List) ...saved.whereType<String>(),
      };

      final newKeys = <String>{};
      final warnings = <String>[];

      const weekdays = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];

      for (final group in groups) {
        if (!ref.mounted ||
            version != _weatherCheckVersion ||
            !state.weatherAlerts ||
            _weatherSuspended) {
          return;
        }

        final city = group.location.trim();
        final schedule = schedules[group];

        if (city.isEmpty || schedule == null) continue;

        final hasOutdoorTasks = schedule.values
            .expand((shifts) => shifts)
            .any((shift) =>
                !shift.isCompleted &&
                _isAssignedToCurrentUser(shift) &&
                _isWeatherSensitive(shift));

        if (!hasOutdoorTasks) continue;

        List<DayForecast> forecast;

        try {
          forecast = await _forecastFor(city);
        } catch (error) {
          debugPrint('Weather reminder unavailable: $error');
          continue;
        }

        if (!ref.mounted ||
            version != _weatherCheckVersion ||
            !state.weatherAlerts ||
            _weatherSuspended) {
          return;
        }

        for (final day in forecast) {
          if (!day.hasRain) continue;

          final weekday = weekdays[day.date.weekday - 1];
          final shifts = schedule[weekday] ?? const <CleaningShift>[];

          for (final shift in shifts) {
            if (shift.isCompleted ||
                !_isAssignedToCurrentUser(shift) ||
                !_isWeatherSensitive(shift)) {
              continue;
            }

            final date =
                day.date.toIso8601String().substring(0, 10);

            final key =
                '$date|${group.id}|${shift.room}|${shift.task}';

            if (notified.contains(key) ||
                !newKeys.add(key)) {
              continue;
            }

            warnings.add(
              '$weekday ${day.date.day}/${day.date.month}: '
              '${shift.task} ($city)',
            );
          }
        }
      }

      if (!ref.mounted ||
          version != _weatherCheckVersion ||
          !state.weatherAlerts ||
          _weatherSuspended ||
          warnings.isEmpty) {
        return;
      }

      await ref.read(reminderServiceProvider).showNow(
        id: ReminderService.weatherId,
        title: 'HouseDuties - Rain forecast',
        body: 'Rain expected. Consider rescheduling: '
            '${warnings.join('; ')}.',
      );

      if (!ref.mounted) return;

      final keys = [...notified, ...newKeys];

      storage.write(
        'weatherAlertKeys',
        keys.reversed.take(100).toList().reversed.toList(),
      );

      debugPrint('HouseDuties weather warning: $warnings');
    } catch (error) {
      debugPrint('Weather reminder error: $error');
    }
  }

  @override
  ReminderSettings build() {
    final storage = ref.watch(storageProvider);

    listenSelf(
      (previous, next) => storage.write('reminderSettings', next.toJson()),
    );

    final saved = storage.read('reminderSettings');
    if (saved is Map<String, dynamic>) {
      return ReminderSettings.fromJson(saved);
    }

    return const ReminderSettings();
  }

  Future<bool> setReminder(
    bool on, {
    required String title,
    required String body,
    required String confirmation,
  }) async {
    final reminders = ref.read(reminderServiceProvider);

    if (on) {
      if (!await reminders.requestPermission()) {
        return false;
      }

      await reminders.scheduleDaily(
        title: title,
        body: body,
      );

      await reminders.showNow(
        title: title,
        body: confirmation,
      );
    } else {
      await reminders.cancel();
    }

    state = state.copyWith(reminder: on);
    await refreshWeeklyCleaningReminders();
    return true;
  }

  Future<void> refreshWeeklyCleaningReminders() async {
    final weatherVersion = ++_weatherCheckVersion;

    if (state.weatherAlerts && !_weatherSuspended) {
      unawaited(_checkWeatherReminders(weatherVersion));
    }
    final reminders = ref.read(reminderServiceProvider);

    if (!state.reminder) {
      await reminders.updateWeeklyReminders({});
      return;
    }

    final groups = ref.read(homeGroupsProvider).groups;
    final schedules = ref.read(weeklyScheduleProvider);

    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    final messages = <int, String>{};

    for (var index = 0; index < weekdays.length; index++) {
      final tasks = <String>[];

      for (final group in groups) {
        final shifts =
            schedules[group]?[weekdays[index]] ?? const <CleaningShift>[];

        for (final shift in shifts) {
          if (shift.isCompleted || !_isAssignedToCurrentUser(shift)) {
            continue;
          }

          tasks.add(
            '${shift.task} (${shift.room}, ${group.name})',
          );
        }
      }

      if (tasks.isNotEmpty) {
        messages[index + 1] =
            'Your cleaning tasks: ${tasks.join(', ')}';
      }
    }

    await reminders.updateWeeklyReminders(messages);
  }
}

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
  ReminderSettingsNotifier.new,
);