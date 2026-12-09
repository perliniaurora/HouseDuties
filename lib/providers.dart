
import 'package:flutter_riverpod/flutter_riverpod.dart';

/*
// HOME GROUP MODEL
class HomeGroup {
  final String name;
  final String location;

  const HomeGroup({
    required this.name,
    required this.location,
  });
}*/

// HOME GROUP MODEL
class HomeGroup {
  final String name;
  final String location;

  const HomeGroup({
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
}

// HOME GROUPS STATE
class HomeGroupsState {
  final List<HomeGroup> groups;
  final HomeGroup? activeGroup;

  const HomeGroupsState({
    required this.groups,
    required this.activeGroup,
  });
}

// HOME GROUPS NOTIFIER
class HomeGroupsNotifier extends Notifier<HomeGroupsState> {
  @override
  HomeGroupsState build() {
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
    return {};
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
    return {};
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
    return {};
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
