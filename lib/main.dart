
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'storage.dart';

import 'screens/cleaning_tasks_page.dart';
import 'screens/shopping_list_page.dart';
import 'screens/weekly_schedule_page.dart';
import 'screens/groups_page.dart';
import 'screens/weather_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = await AppStorage.open();

  runApp(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        storageProvider.overrideWithValue(storage),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'HouseDuties',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
        ),
        useMaterial3: true,
      ),
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends ConsumerStatefulWidget {
  const MyHomePage({super.key});

  @override
  ConsumerState<MyHomePage> createState() =>
      _MyHomePageState();
}

class _MyHomePageState
    extends ConsumerState<MyHomePage> {
  int selectedIndex = 0;

  void openGroups() {
    setState(() {
      selectedIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final groupsState = ref.watch(homeGroupsProvider);
    final activeGroup = groupsState.activeGroup;

    return Scaffold(
      appBar: AppBar(
        title: const Text('HouseDuties'),
      ),

      body: IndexedStack(
        index: selectedIndex,
        children: [
          ActivitiesPage(
            activeGroup: activeGroup,
            onOpenGroups: openGroups,
          ),
          const GroupsPage(),
          const Center(
            child: Text('Friends - Coming soon'),
          ),
          const Center(
            child: Text('Account - Coming soon'),
          ),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: 'Activities',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'Groups',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_add_outlined),
            selectedIcon: Icon(Icons.person_add),
            label: 'Friends',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_circle_outlined),
            selectedIcon: Icon(Icons.account_circle),
            label: 'Account',
          ),
        ],
      ),
    );
  }
}

class ActivitiesPage extends StatelessWidget {
  final HomeGroup? activeGroup;
  final VoidCallback onOpenGroups;

  const ActivitiesPage({
    super.key,
    required this.activeGroup,
    required this.onOpenGroups,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Welcome home!',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Organize your shared home in one place.',
        ),
        const SizedBox(height: 24),

        // ACTIVE GROUP
        Card(
          child: ListTile(
            leading: const Icon(Icons.home_outlined),
            title: Text(
              activeGroup == null
                  ? 'No active group'
                  : 'Active Group: ${activeGroup!.name}',
            ),
            subtitle: Text(
              activeGroup == null
                  ? 'Create or select a group'
                  : activeGroup!.location,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpenGroups,
          ),
        ),

        const SizedBox(height: 24),

        // CLEANING TASKS
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.cleaning_services_outlined,
            ),
            title: const Text('Cleaning Tasks'),
            subtitle: const Text('Manage tasks by room'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      const CleaningTasksPage(),
                ),
              );
            },
          ),
        ),

        // WEEKLY SCHEDULE
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.calendar_month_outlined,
            ),
            title: const Text('Weekly Schedule'),
            subtitle: const Text('Organize cleaning shifts'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      const WeeklySchedulePage(),
                ),
              );
            },
          ),
        ),

        // SHOPPING LIST
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.shopping_cart_outlined,
            ),
            title: const Text('Shopping List'),
            subtitle: const Text(
              'Keep track of shared cleaning supplies',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      const ShoppingListPage(),
                ),
              );
            },
          ),
        ),

        // WEATHER
        Card(
          child: ListTile(
            leading: const Icon(Icons.cloud_outlined),
            title: const Text('Weather'),
            subtitle: const Text(
              'Check the forecast for your home',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => WeatherPage(
                    location: activeGroup?.location ?? '',
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
