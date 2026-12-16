import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/home_groups_provider.dart';
import '../screens/account/account_page.dart';
import '../screens/cleaning/cleaning_tasks_page.dart';
import '../screens/groups/groups_page.dart';
import '../screens/home/home_page.dart';
import '../screens/home/widgets/home_menu.dart';
import '../screens/notifications/notifications_page.dart';
import '../screens/schedule/weekly_schedule_page.dart';
import '../screens/shopping/shopping_list_page.dart';
import '../screens/weather/weather_page.dart';

class MyHomePage extends ConsumerStatefulWidget {
  const MyHomePage({super.key});

  @override
  ConsumerState<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends ConsumerState<MyHomePage> {
  int selectedIndex = 0;
  String? _focusedRoom;

  final ScrollController _homeController = ScrollController();

  @override
  void dispose() {
    _homeController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() {
      selectedIndex = index;
      _focusedRoom = null;
    });
  }

  void _openRoomTasks(String room) {
    setState(() {
      _focusedRoom = room;
      selectedIndex = 1;
    });
  }

  void _openPage(Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(),
          body: SafeArea(top: false, child: page),
        ),
      ),
    );
  }

  void openGroups() => _openPage(const GroupsPage());

  void openAccount() => _openPage(const AccountPage());

  void openNotifications() => _openPage(const NotificationsPage());

  NavigationDestination _destination(
    IconData icon,
    IconData selectedIcon,
    String label,
  ) {
    return NavigationDestination(
      icon: Icon(icon),
      selectedIcon: Icon(
        selectedIcon,
        color: Theme.of(context).colorScheme.onPrimary,
      ),
      label: label,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeGroup = ref.watch(homeGroupsProvider).activeGroup;
    final location = activeGroup?.location ?? '';

    final page = switch (selectedIndex) {
      1 => CleaningTasksPage(focusedRoom: _focusedRoom),
      2 => WeeklySchedulePage(onOpenRoom: _openRoomTasks),
      3 => WeatherPage(key: ValueKey(location), location: location),
      4 => const ShoppingListPage(),
      _ => HomePage(
        activeGroup: activeGroup,
        onOpenGroups: openGroups,
        onOpenTasks: () => _selectTab(1),
        onOpenSchedule: () => _selectTab(2),
        onOpenWeather: () => _selectTab(3),
        onOpenShopping: () => _selectTab(4),
        scrollController: _homeController,
      ),
    };

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: selectedIndex == 0
          ? AppBar(
              title: const Text('HouseDuties'),
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              scrolledUnderElevation: 0,
            )
          : null,
      drawer: selectedIndex == 0
          ? HomeMenu(
              onOpenAccount: openAccount,
              onOpenNotifications: openNotifications,
              onOpenGroups: openGroups,
            )
          : null,
      body: SafeArea(bottom: false, child: page),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            indicatorColor: Theme.of(context).colorScheme.primary,
            selectedIndex: selectedIndex,
            onDestinationSelected: _selectTab,
            destinations: [
              _destination(Icons.home_outlined, Icons.home, 'Home'),
              _destination(Icons.checklist_outlined, Icons.checklist, 'Tasks'),
              _destination(
                Icons.calendar_month_outlined,
                Icons.calendar_month,
                'Schedule',
              ),
              _destination(
                Icons.wb_cloudy_outlined,
                Icons.wb_cloudy,
                'Weather',
              ),
              _destination(
                Icons.shopping_cart_outlined,
                Icons.shopping_cart,
                'Shopping List',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
