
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
