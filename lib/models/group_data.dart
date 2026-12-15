import 'group_member.dart';
import 'home_group.dart';
import 'cleaning_task.dart';
import 'shopping_item.dart';
import 'cleaning_shift.dart';

// Alias di tipo per evitare generic annidati
typedef RoomTasksMap = Map<String, List<CleaningTask>>;
typedef GroupTasksMap = Map<HomeGroup, RoomTasksMap>;
typedef GroupShoppingMap = Map<HomeGroup, List<ShoppingItem>>;
typedef WeeklyShiftsMap = Map<String, List<CleaningShift>>;
typedef GroupScheduleMap = Map<HomeGroup, WeeklyShiftsMap>;
typedef GroupMembersMap = Map<String, List<GroupMember>>;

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

List<ShoppingItem> initialShoppingItems() {
  return [
    const ShoppingItem(name: 'Dish soap'),
    const ShoppingItem(name: 'Sponges'),
    const ShoppingItem(name: 'Trash bags'),
    const ShoppingItem(name: 'Bathroom cleaner'),
    const ShoppingItem(name: 'Laundry detergent'),
  ];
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
