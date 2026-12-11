
/*
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'notifications.dart';

import 'storage.dart';

// LAB 5 - Storage provider
final storageProvider = Provider<AppStorage>((ref) {
  throw UnimplementedError('storageProvider is set in main()');
});

// LAB 5 - Notifications service
final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(),
);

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
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HomeGroup &&
          runtimeType == other.runtimeType &&
          name == other.name &&
          location == other.location;

  @override
  int get hashCode => Object.hash(name, location);
  // LAB 5: object -> JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'location': location,
    };
  }

  // LAB 5: JSON -> object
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

// HOME GROUPS NOTIFIER
class HomeGroupsNotifier extends Notifier<HomeGroupsState> {
  @override
  HomeGroupsState build() {
    final storage = ref.watch(storageProvider);

    // LAB 5: save every state change
    listenSelf(
      (previous, next) =>
          storage.write('homeGroups', next.toJson()),
    );

    // LAB 5: restore saved state
    final saved = storage.read('homeGroups');

    if (saved is Map<String, dynamic>) {
      return HomeGroupsState.fromJson(saved);
    }

    return const HomeGroupsState(
      groups: [],
      activeGroup: null,
    );
  }

  void addGroup(String name, String location) {
    final groupName = name.trim();
    final groupLocation = location.trim();

    if (groupName.isEmpty || groupLocation.isEmpty) {
      return;
    }

    final newGroup = HomeGroup(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: groupName,
      location: groupLocation,
    );

    state = HomeGroupsState(
      groups: [...state.groups, newGroup],
      activeGroup: newGroup,
    );
  }

  void selectGroup(HomeGroup group) {
    state = HomeGroupsState(
      groups: state.groups,
      activeGroup: group,
    );
  }
}

// HOME GROUPS PROVIDER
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

  // LAB 5: object -> JSON
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'isCompleted': isCompleted,
    };
  }

  // LAB 5: JSON -> object
  factory CleaningTask.fromJson(Map<String, dynamic> json) {
    return CleaningTask(
      name: json['name'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}

// INITIAL CLEANING TASKS
Map<String, List<CleaningTask>> initialCleaningTasks() {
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

// CLEANING TASKS NOTIFIER
class CleaningTasksNotifier extends Notifier<
    Map<HomeGroup, Map<String, List<CleaningTask>>>> {
  @override
  Map<HomeGroup, Map<String, List<CleaningTask>>> build() {
    final storage = ref.watch(storageProvider);

    // LAB 5: save whenever the state changes
    listenSelf((previous, next) {
      final json = <String, dynamic>{};

      for (final entry in next.entries) {
        if (entry.key.id.isEmpty) continue;

        json[entry.key.id] = {
          for (final room in entry.value.entries)
            room.key: room.value
                .map((task) => task.toJson())
                .toList(),
        };
      }

      storage.write('cleaningTasks', json);
    });

    // LAB 5: restore the saved state
    final saved = storage.read('cleaningTasks');

    if (saved is! Map<String, dynamic>) {
      return {};
    }

    final groups = ref.read(homeGroupsProvider).groups;

    final restored =
        <HomeGroup, Map<String, List<CleaningTask>>>{};

    for (final group in groups) {
      final savedRooms = saved[group.id];

      if (savedRooms is! Map<String, dynamic>) {
        continue;
      }

      final rooms = <String, List<CleaningTask>>{};

      for (final room in savedRooms.entries) {
        final savedTasks = room.value;

        if (savedTasks is! List<dynamic>) {
          continue;
        }

        rooms[room.key] = [
          for (final task in savedTasks)
            if (task is Map<String, dynamic>)
              CleaningTask.fromJson(task),
        ];
      }

      restored[group] = rooms;
    }

    return restored;
  }

  Map<String, List<CleaningTask>> roomsFor(HomeGroup group) {
    return state[group] ?? initialCleaningTasks();
  }

  bool addRoom(HomeGroup group, String roomName) {
    final name = roomName.trim();

    if (name.isEmpty) {
      return false;
    }

    final rooms = roomsFor(group);

    final alreadyExists = rooms.keys.any(
      (room) => room.toLowerCase() == name.toLowerCase(),
    );

    if (alreadyExists) {
      return false;
    }

    state = {
      ...state,
      group: {
        ...rooms,
        name: <CleaningTask>[],
      },
    };

    return true;
  }

  void addTask(
    HomeGroup group,
    String roomName,
    String taskName,
  ) {
    final name = taskName.trim();

    if (name.isEmpty) {
      return;
    }

    final rooms = roomsFor(group);
    final tasks = rooms[roomName];

    if (tasks == null) {
      return;
    }

    state = {
      ...state,
      group: {
        ...rooms,
        roomName: [
          ...tasks,
          CleaningTask(name: name),
        ],
      },
    };
  }

  void setTaskCompleted(
    HomeGroup group,
    String roomName,
    int taskIndex,
    bool isCompleted,
  ) {
    final rooms = roomsFor(group);
    final tasks = rooms[roomName];

    if (tasks == null ||
        taskIndex < 0 ||
        taskIndex >= tasks.length) {
      return;
    }

    final updatedTasks = List<CleaningTask>.from(tasks);

    updatedTasks[taskIndex] = tasks[taskIndex].copyWith(
      isCompleted: isCompleted,
    );

    state = {
      ...state,
      group: {
        ...rooms,
        roomName: updatedTasks,
      },
    };
  }
}

// CLEANING TASKS PROVIDER
final cleaningTasksProvider = NotifierProvider<
    CleaningTasksNotifier,
    Map<HomeGroup, Map<String, List<CleaningTask>>>>(
  CleaningTasksNotifier.new,
);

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

  // LAB 5: object -> JSON
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'isBought': isBought,
    };
  }

  // LAB 5: JSON -> object
  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    return ShoppingItem(
      name: json['name'] as String? ?? '',
      isBought: json['isBought'] as bool? ?? false,
    );
  }
}

// INITIAL SHOPPING LIST
List<ShoppingItem> initialShoppingItems() {
  return [
    const ShoppingItem(name: 'Dish soap'),
    const ShoppingItem(name: 'Sponges'),
    const ShoppingItem(name: 'Trash bags'),
    const ShoppingItem(name: 'Bathroom cleaner'),
    const ShoppingItem(name: 'Laundry detergent'),
  ];
}

// SHOPPING LIST NOTIFIER
class ShoppingListNotifier
    extends Notifier<Map<HomeGroup, List<ShoppingItem>>> {

  @override
  Map<HomeGroup, List<ShoppingItem>> build() {
    final storage = ref.watch(storageProvider);

    // LAB 5: save whenever the state changes
    listenSelf((previous, next) {
      final json = <String, dynamic>{};

      for (final entry in next.entries) {
        if (entry.key.id.isEmpty) continue;

        json[entry.key.id] = entry.value
            .map((item) => item.toJson())
            .toList();
      }

      storage.write('shoppingList', json);
    });

    // LAB 5: restore the saved state
    final saved = storage.read('shoppingList');

    if (saved is! Map<String, dynamic>) {
      return {};
    }

    final groups = ref.read(homeGroupsProvider).groups;
    final restored = <HomeGroup, List<ShoppingItem>>{};

    for (final group in groups) {
      final savedItems = saved[group.id];

      if (savedItems is! List<dynamic>) {
        continue;
      }

      restored[group] = [
        for (final item in savedItems)
          if (item is Map<String, dynamic>)
            ShoppingItem.fromJson(item),
      ];
    }

    return restored;
  }

  List<ShoppingItem> itemsFor(HomeGroup group) {
    return state[group] ?? initialShoppingItems();
  }

  void addItem(HomeGroup group, String itemName) {
    final name = itemName.trim();

    if (name.isEmpty) {
      return;
    }

    final items = itemsFor(group);

    state = {
      ...state,
      group: [
        ...items,
        ShoppingItem(name: name),
      ],
    };
  }

  void removeItem(HomeGroup group, int itemIndex) {
    final items = itemsFor(group);

    if (itemIndex < 0 || itemIndex >= items.length) {
      return;
    }

    final updatedItems = List<ShoppingItem>.from(items);

    updatedItems.removeAt(itemIndex);

    state = {
      ...state,
      group: updatedItems,
    };
  }

  void setItemBought(
    HomeGroup group,
    int itemIndex,
    bool isBought,
  ) {
    final items = itemsFor(group);

    if (itemIndex < 0 || itemIndex >= items.length) {
      return;
    }

    final updatedItems = List<ShoppingItem>.from(items);

    updatedItems[itemIndex] = items[itemIndex].copyWith(
      isBought: isBought,
    );

    state = {
      ...state,
      group: updatedItems,
    };
  }
}

// SHOPPING LIST PROVIDER
final shoppingListProvider = NotifierProvider<
    ShoppingListNotifier,
    Map<HomeGroup, List<ShoppingItem>>>(
  ShoppingListNotifier.new,
);

// WEEKLY SCHEDULE MODEL
class CleaningShift {
  final String task;
  final String room;
  final String assignedTo;
  final bool isCompleted;

  const CleaningShift({
    required this.task,
    required this.room,
    required this.assignedTo,
    this.isCompleted = false,
  });

  CleaningShift copyWith({
    String? task,
    String? room,
    String? assignedTo,
    bool? isCompleted,
  }) {
    return CleaningShift(
      task: task ?? this.task,
      room: room ?? this.room,
      assignedTo: assignedTo ?? this.assignedTo,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  // LAB 5: object -> JSON
  Map<String, dynamic> toJson() {
    return {
      'task': task,
      'room': room,
      'assignedTo': assignedTo,
      'isCompleted': isCompleted,
    };
  }

  // LAB 5: JSON -> object
  factory CleaningShift.fromJson(Map<String, dynamic> json) {
    return CleaningShift(
      task: json['task'] as String? ?? '',
      room: json['room'] as String? ?? '',
      assignedTo: json['assignedTo'] as String? ?? '',
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}

// INITIAL WEEKLY SCHEDULE
Map<String, List<CleaningShift>> initialWeeklySchedule() {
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

// WEEKLY SCHEDULE NOTIFIER
class WeeklyScheduleNotifier extends Notifier<
    Map<HomeGroup, Map<String, List<CleaningShift>>>> {

  @override
  Map<HomeGroup, Map<String, List<CleaningShift>>> build() {
    final storage = ref.watch(storageProvider);

    // LAB 5: save whenever the state changes
    listenSelf((previous, next) {
      final json = <String, dynamic>{};

      for (final entry in next.entries) {
        if (entry.key.id.isEmpty) continue;

        json[entry.key.id] = {
          for (final day in entry.value.entries)
            day.key: day.value
                .map((shift) => shift.toJson())
                .toList(),
        };
      }

      storage.write('weeklySchedule', json);
    });

    // LAB 5: restore the saved state
    final saved = storage.read('weeklySchedule');

    if (saved is! Map<String, dynamic>) {
      return {};
    }

    final groups = ref.read(homeGroupsProvider).groups;

    final restored =
        <HomeGroup, Map<String, List<CleaningShift>>>{};

    for (final group in groups) {
      final savedDays = saved[group.id];

      if (savedDays is! Map<String, dynamic>) {
        continue;
      }

      final schedule = <String, List<CleaningShift>>{};

      for (final day in savedDays.entries) {
        final savedShifts = day.value;

        if (savedShifts is! List<dynamic>) {
          continue;
        }

        schedule[day.key] = [
          for (final shift in savedShifts)
            if (shift is Map<String, dynamic>)
              CleaningShift.fromJson(shift),
        ];
      }

      restored[group] = schedule;
    }

    return restored;
  }

  Map<String, List<CleaningShift>> shiftsFor(
    HomeGroup group,
  ) {
    return state[group] ?? initialWeeklySchedule();
  }

  void addShift(
    HomeGroup group,
    String day,
    CleaningShift shift,
  ) {
    final schedule = shiftsFor(group);
    final shifts = schedule[day];

    if (shifts == null) {
      return;
    }

    state = {
      ...state,
      group: {
        ...schedule,
        day: [
          ...shifts,
          shift,
        ],
      },
    };
  }

  void setShiftCompleted(
    HomeGroup group,
    String day,
    int shiftIndex,
    bool isCompleted,
  ) {
    final schedule = shiftsFor(group);
    final shifts = schedule[day];

    if (shifts == null ||
        shiftIndex < 0 ||
        shiftIndex >= shifts.length) {
      return;
    }

    final updatedShifts = List<CleaningShift>.from(shifts);

    updatedShifts[shiftIndex] =
        shifts[shiftIndex].copyWith(
      isCompleted: isCompleted,
    );

    state = {
      ...state,
      group: {
        ...schedule,
        day: updatedShifts,
      },
    };
  }
}

// WEEKLY SCHEDULE PROVIDER
final weeklyScheduleProvider = NotifierProvider<
    WeeklyScheduleNotifier,
    Map<HomeGroup, Map<String, List<CleaningShift>>>>(
  WeeklyScheduleNotifier.new,
);

// ROOMMATES - LAB 4 AND LAB 5
class RoommatesNotifier extends Notifier<Map<String, List<String>>> {
  @override
  Map<String, List<String>> build() {
    final storage = ref.watch(storageProvider);

    // LAB 5: save changes to the JSON file
    listenSelf((previous, next) {
      storage.write('roommates', next);
    });

    // LAB 5: restore saved roommates
    final saved = storage.read('roommates');

    if (saved is! Map<String, dynamic>) {
      return {};
    }

    final restored = <String, List<String>>{};

    for (final entry in saved.entries) {
      if (entry.value is List<dynamic>) {
        restored[entry.key] =
            (entry.value as List<dynamic>).whereType<String>().toList();
      }
    }

    return restored;
  }

  bool addRoommate(HomeGroup group, String roommateName) {
    final name = roommateName.trim();

    if (name.isEmpty || group.id.isEmpty) {
      return false;
    }

    final current = state[group.id] ?? const <String>[];

    if (current.any(
      (member) => member.toLowerCase() == name.toLowerCase(),
    )) {
      return false;
    }

    state = {
      ...state,
      group.id: [...current, name],
    };

    return true;
  }

  void removeRoommate(HomeGroup group, String roommateName) {
    final current = state[group.id] ?? const <String>[];

    state = {
      ...state,
      group.id: current
          .where((member) => member != roommateName)
          .toList(),
    };
  }
}

final roommatesProvider =
    NotifierProvider<RoommatesNotifier, Map<String, List<String>>>(
  RoommatesNotifier.new,
);

// ACCOUNT PROFILE - LAB 4 AND LAB 5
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

    // LAB 5: save changes
    listenSelf((previous, next) {
      storage.write('accountProfile', next.toJson());
    });

    // LAB 5: restore saved data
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

// DAILY REMINDER SETTINGS - LAB 5
class ReminderSettings {
  final bool reminder;

  const ReminderSettings({
    this.reminder = false,
  });

  ReminderSettings copyWith({bool? reminder}) {
    return ReminderSettings(
      reminder: reminder ?? this.reminder,
    );
  }

  Map<String, dynamic> toJson() {
    return {'reminder': reminder};
  }

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    return ReminderSettings(
      reminder: json['reminder'] as bool? ?? false,
    );
  }
}

class ReminderSettingsNotifier extends Notifier<ReminderSettings> {
  @override
  ReminderSettings build() {
    final storage = ref.watch(storageProvider);

    // LAB 5: persist changes
    listenSelf(
      (previous, next) =>
          storage.write('reminderSettings', next.toJson()),
    );

    final saved = storage.read('reminderSettings');

    if (saved is Map<String, dynamic>) {
      return ReminderSettings.fromJson(saved);
    }

    return const ReminderSettings();
  }

  // LAB 5: request permission, schedule or cancel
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

  // Refresh weekly notifications for the current local profile.
  Future<void> refreshWeeklyCleaningReminders() async {
    final reminders = ref.read(reminderServiceProvider);

    if (!state.reminder) {
      await reminders.updateWeeklyReminders({});
      return;
    }

    final profileName =
        ref.read(accountProfileProvider).name.trim().toLowerCase();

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

    if (profileName.isNotEmpty) {
      for (var index = 0; index < weekdays.length; index++) {
        final tasks = <String>[];

        for (final group in groups) {
          final shifts =
              schedules[group]?[weekdays[index]] ??
              const <CleaningShift>[];

          for (final shift in shifts) {
            if (shift.isCompleted ||
                shift.assignedTo.trim().toLowerCase() !=
                    profileName) {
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
    }

    await reminders.updateWeeklyReminders(messages);
  }

}

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
  ReminderSettingsNotifier.new,
);
*/




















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
typedef GroupRoommatesMap = Map<String, List<String>>;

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

  @override
  GroupTasksMap build() {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final sync = ref.watch(syncServiceProvider);

    _sub?.cancel();

    if (activeGroup == null || activeGroup.id.isEmpty) {
      return {};
    }

    _sub = sync.watchCleaningTasks(activeGroup.id).listen((rooms) {
      state = {
        ...state,
        activeGroup: rooms,
      };
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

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
}

final cleaningTasksProvider =
    NotifierProvider<CleaningTasksNotifier, GroupTasksMap>(
  CleaningTasksNotifier.new,
);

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
  final bool isCompleted;

  const CleaningShift({
    required this.task,
    required this.room,
    required this.assignedTo,
    this.isCompleted = false,
  });

  CleaningShift copyWith({
    String? task,
    String? room,
    String? assignedTo,
    bool? isCompleted,
  }) {
    return CleaningShift(
      task: task ?? this.task,
      room: room ?? this.room,
      assignedTo: assignedTo ?? this.assignedTo,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'task': task,
      'room': room,
      'assignedTo': assignedTo,
      'isCompleted': isCompleted,
    };
  }

  factory CleaningShift.fromJson(Map<String, dynamic> json) {
    return CleaningShift(
      task: json['task'] as String? ?? '',
      room: json['room'] as String? ?? '',
      assignedTo: json['assignedTo'] as String? ?? '',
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

// WEEKLY SCHEDULE NOTIFIER (sincronizzato per gruppo attivo)
class WeeklyScheduleNotifier extends Notifier<GroupScheduleMap> {
  @override
  GroupScheduleMap build() {
    // Listen to changes in group membership, not group selection.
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
}

final weeklyScheduleProvider =
    NotifierProvider<WeeklyScheduleNotifier, GroupScheduleMap>(
  WeeklyScheduleNotifier.new,
);

// ROOMMATES (sincronizzati per gruppo attivo)
class RoommatesNotifier extends Notifier<GroupRoommatesMap> {
  StreamSubscription<List<String>>? _sub;

  @override
  GroupRoommatesMap build() {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final sync = ref.watch(syncServiceProvider);

    _sub?.cancel();

    if (activeGroup == null || activeGroup.id.isEmpty) {
      return {};
    }

    _sub = sync.watchRoommates(activeGroup.id).listen((members) {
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

  Future<bool> addRoommate(HomeGroup group, String roommateName) async {
    final name = roommateName.trim();
    if (name.isEmpty || group.id.isEmpty) return false;

    final current = state[group.id] ?? const <String>[];
    if (current.any(
      (member) => member.toLowerCase() == name.toLowerCase(),
    )) {
      return false;
    }

    final updated = [...current, name];
    state = {
      ...state,
      group.id: updated,
    };

    await ref.read(syncServiceProvider).updateRoommates(group.id, updated);
    return true;
  }

  Future<void> removeRoommate(HomeGroup group, String roommateName) async {
    if (group.id.isEmpty) return;

    final current = state[group.id] ?? const <String>[];
    final updated =
        current.where((member) => member != roommateName).toList();

    state = {
      ...state,
      group.id: updated,
    };

    await ref.read(syncServiceProvider).updateRoommates(group.id, updated);
  }
}

final roommatesProvider =
    NotifierProvider<RoommatesNotifier, GroupRoommatesMap>(
  RoommatesNotifier.new,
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

          // Do not repeatedly notify for the same rainy day.
          if (previousTime != null &&
              !previousTime.isAfter(now)) {
            plannedTimes[key] =
                previousTime.toIso8601String();
            continue;
          }

          var at = rain.subtract(
            const Duration(hours: 1),
          );

          // If rain is expected soon, warn as soon as possible.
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
      final profileName =
          ref.read(accountProfileProvider).name.trim().toLowerCase();

      if (profileName.isEmpty) return;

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
            !state.weatherAlerts || _weatherSuspended) {
          return;
        }

        final city = group.location.trim();
        final schedule = schedules[group];

        if (city.isEmpty || schedule == null) continue;

        final hasOutdoorTasks = schedule.values
            .expand((shifts) => shifts)
            .any((shift) =>
                !shift.isCompleted &&
                shift.assignedTo.trim().toLowerCase() == profileName &&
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
            !state.weatherAlerts || _weatherSuspended) {
          return;
        }

        for (final day in forecast) {
          if (!day.hasRain) continue;

          final weekday = weekdays[day.date.weekday - 1];
          final shifts = schedule[weekday] ?? const <CleaningShift>[];

          for (final shift in shifts) {
            if (shift.isCompleted ||
                shift.assignedTo.trim().toLowerCase() != profileName ||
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
          !state.weatherAlerts || _weatherSuspended ||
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

    final profileName =
        ref.read(accountProfileProvider).name.trim().toLowerCase();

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

    if (profileName.isNotEmpty) {
      for (var index = 0; index < weekdays.length; index++) {
        final tasks = <String>[];

        for (final group in groups) {
          final shifts =
              schedules[group]?[weekdays[index]] ?? const <CleaningShift>[];

          for (final shift in shifts) {
            if (shift.isCompleted ||
                shift.assignedTo.trim().toLowerCase() != profileName) {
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

  @override
  GroupTasksMap build() {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final sync = ref.watch(syncServiceProvider);

    _sub?.cancel();

    if (activeGroup == null || activeGroup.id.isEmpty) {
      return {};
    }

    _sub = sync.watchCleaningTasks(activeGroup.id).listen((rooms) {
      state = {
        ...state,
        activeGroup: rooms,
      };
    });

    ref.onDispose(() {
      _sub?.cancel();
    });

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
}

final cleaningTasksProvider =
    NotifierProvider<CleaningTasksNotifier, GroupTasksMap>(
  CleaningTasksNotifier.new,
);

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