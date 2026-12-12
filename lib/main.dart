


import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'auth_gate.dart';
import 'providers.dart';

import 'screens/account_page.dart';
import 'screens/cleaning_tasks_page.dart';
import 'screens/shopping_list_page.dart';
import 'screens/weekly_schedule_page.dart';
import 'screens/groups_page.dart';
import 'screens/weather_page.dart';

/// Permette lo scorrimento tramite touch, trackpad, mouse e stylus.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // LAB 4: Riverpod manages the application state.
  // Local storage is now loaded separately for each authenticated user
  // inside AuthGate.
  runApp(
    ProviderScope(
      retry: (retryCount, error) => null,
      child: AuthGate(
        appBuilder: (home) => MyApp(home: home),
        home: const MyHomePage(),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  final Widget home;

  const MyApp({
    super.key,
    this.home = const MyHomePage(),
  });

  static const Color creamBg = Color(0xFFF6F1E8);
  static const Color cardBg = Color(0xFFFAF7F2);
  static const Color cardBorder = Color(0xFFE5DFD5);
  static const Color sageAccent = Color(0xFF75947D);
  static const Color sageBanner = Color(0xFF8CA692);
  static const Color inkDark = Color(0xFF1A1A1A);
  static const Color inkMuted = Color(0xFF5A5650);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      scrollBehavior: const AppScrollBehavior(),
      title: 'HouseDuties',
      theme: ThemeData(
        scaffoldBackgroundColor: creamBg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: sageAccent,
          surface: creamBg,
        ),
        useMaterial3: true,
      ),
      home: home,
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

  final ScrollController _activitiesController = ScrollController();

  @override
  void dispose() {
    _activitiesController.dispose();
    super.dispose();
  }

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
      backgroundColor: MyApp.creamBg,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: selectedIndex,
          children: [
            ActivitiesPage(
              activeGroup: activeGroup,
              onOpenGroups: openGroups,
              scrollController: _activitiesController,
            ),
            const GroupsPage(),
            const AccountPage(),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFEDE8DF),
          border: Border(
            top: BorderSide(color: MyApp.cardBorder),
          ),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            indicatorColor: MyApp.sageAccent,
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) {
              setState(() {
                selectedIndex = index;
              });
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.checklist_outlined),
                selectedIcon: Icon(Icons.checklist, color: Colors.white),
                label: 'Activities',
              ),
              NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(Icons.groups, color: Colors.white),
                label: 'Groups',
              ),
              NavigationDestination(
                icon: Icon(Icons.account_circle_outlined),
                selectedIcon: Icon(Icons.account_circle, color: Colors.white),
                label: 'Account',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ActivitiesPage extends StatelessWidget {
  final HomeGroup? activeGroup;
  final VoidCallback onOpenGroups;
  final ScrollController scrollController;

  const ActivitiesPage({
    super.key,
    required this.activeGroup,
    required this.onOpenGroups,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // TOP BAR FISSA
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: const Text(
            'HouseDuties',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: MyApp.inkDark,
            ),
          ),
        ),

        // CONTENUTO SCORREVOLE
        Expanded(
          child: Scrollbar(
            controller: scrollController,
            thumbVisibility: true,
            interactive: true,
            child: ListView(
              controller: scrollController,
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
              children: [
                const Text(
                  'Welcome home!',
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: MyApp.inkDark,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Organize your shared home in one place.',
                  style: TextStyle(
                    fontSize: 17,
                    color: MyApp.inkMuted,
                  ),
                ),

                const SizedBox(height: 22),

                // ACTIVE GROUP BANNER
                Card(
                  color: MyApp.sageBanner,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onOpenGroups,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              activeGroup == null
                                  ? Icons.add_home_outlined
                                  : Icons.home_outlined,
                              size: 32,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        activeGroup == null
                                            ? 'NO GROUP SELECTED'
                                            : 'ACTIVE GROUP',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.5,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    const Icon(
                                      Icons.swap_horiz,
                                      size: 18,
                                      color: Colors.white70,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  activeGroup == null
                                      ? 'Choose a home group'
                                      : activeGroup!.name,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                if (activeGroup != null) ...[
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on_outlined,
                                        size: 14,
                                        color: Colors.white70,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          activeGroup!.location,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  activeGroup == null
                                      ? 'Tap here to select or create a group. All sections below depend on your active home.'
                                      : 'Sections below show tasks, shifts, supplies and weather for this group. Tap to switch.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.3,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 26),

                const Text(
                  'Sections',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: MyApp.inkDark,
                  ),
                ),

                const SizedBox(height: 14),

                GridView.count(
                  primary: false,
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.92,
                  children: [
                    // CLEANING TASKS
                    _SectionCard(
                      icon: Icons.cleaning_services_outlined,
                      iconColor: const Color(0xFF4F86C6),
                      badgeText: 'By room',
                      badgeColor: const Color(0xFFDDE8FA),
                      title: 'Cleaning Tasks',
                      subtitle: 'Manage tasks by room',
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

                    // WEEKLY SCHEDULE
                    _SectionCard(
                      icon: Icons.calendar_month_outlined,
                      iconColor: const Color(0xFFE08A3C),
                      badgeText: 'Shifts',
                      badgeColor: const Color(0xFFFCE7D2),
                      title: 'Weekly Schedule',
                      subtitle: 'Organize cleaning shifts',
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

                    // SHOPPING LIST
                    _SectionCard(
                      icon: Icons.shopping_cart_outlined,
                      iconColor: const Color(0xFF5A9A68),
                      badgeText: 'Supplies',
                      badgeColor: const Color(0xFFDDF0E2),
                      title: 'Shopping List',
                      subtitle: 'Track shared cleaning supplies',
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

                    // WEATHER
                    _SectionCard(
                      icon: Icons.wb_cloudy_outlined,
                      iconColor: const Color(0xFFF2B738),
                      badgeText: 'Forecast',
                      badgeColor: const Color(0xFFEADDFB),
                      title: 'Weather',
                      subtitle: 'Forecast for your home',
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
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String badgeText;
  final Color badgeColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SectionCard({
    required this.icon,
    required this.iconColor,
    required this.badgeText,
    required this.badgeColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: MyApp.cardBg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: MyApp.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, size: 32, color: iconColor),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      badgeText,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: MyApp.inkDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 13,
                  color: MyApp.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}