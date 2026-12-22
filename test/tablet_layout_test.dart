import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/app/adaptive_navigation.dart';
import 'package:house_duties/app/app_theme.dart';
import 'package:house_duties/models/calendar_group_data.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/cleaning_task.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/models/shopping_item.dart';
import 'package:house_duties/providers/calendar_schedule_provider.dart';
import 'package:house_duties/providers/cleaning_tasks_provider.dart';
import 'package:house_duties/providers/holidays_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/screens/cleaning/cleaning_tasks_page.dart';
import 'package:house_duties/screens/schedule/schedule_page.dart';
import 'package:house_duties/screens/schedule/widgets/schedule_calendar.dart';
import 'package:house_duties/screens/shopping/widgets/shopping_pending_list.dart';
import 'package:house_duties/screens/weather/weather_page.dart';
import 'package:house_duties/services/weather_api.dart';
import 'package:house_duties/utils/schedule_dates.dart';
import 'package:house_duties/widgets/adaptive_layout.dart';

const _group = HomeGroup(id: 'test', name: 'Test home', location: 'Parma');

class _TestGroups extends HomeGroupsNotifier {
  @override
  HomeGroupsState build() =>
      const HomeGroupsState(groups: [_group], activeGroup: _group);
}

class _TestWeather extends WeatherService {
  int currentCalls = 0;
  int forecastCalls = 0;

  @override
  Future<Weather> fetchCurrent(String city) async {
    currentCalls++;
    return const Weather(
      name: 'Parma',
      condition: 'Clear',
      description: 'Clear sky',
      temp: 12,
      feelsLike: 10,
      humidity: 55,
      windKmh: 8,
    );
  }

  @override
  Future<List<DayForecast>> fetchForecast(String city) async {
    forecastCalls++;
    return [
      DayForecast(
        date: DateTime.now(),
        minTemp: 5,
        maxTemp: 12,
        condition: 'Clear',
      ),
    ];
  }
}

Future<void> _resize(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  await tester.pumpAndSettle();
}

void main() {
  test('Responsive breakpoint uses available logical width', () {
    expect(AdaptiveLayout.columnsFor(390), 1);
    expect(AdaptiveLayout.columnsFor(715), 1);
    expect(AdaptiveLayout.columnsFor(716), 2);
    expect(AdaptiveLayout.columnsFor(1100), 2);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'Navigation changes on resize and retains page state in $mode',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.binding.setSurfaceSize(const Size(390, 844));
        var index = 0;
        var count = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
            home: StatefulBuilder(
              builder: (context, setState) => AdaptiveNavigationScaffold(
                selectedIndex: index,
                onDestinationSelected: (value) => setState(() => index = value),
                page: StatefulBuilder(
                  builder: (context, refresh) => Center(
                    child: TextButton(
                      onPressed: () => refresh(() => count++),
                      child: Text('Count: $count'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(NavigationBar), findsOneWidget);
        await tester.tap(find.text('Schedule'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Count: 0'));
        await tester.pumpAndSettle();
        final pageElement = tester.element(
          find.byKey(const ValueKey('active-page')),
        );
        await _resize(tester, const Size(1024, 768));

        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(
          tester
              .widget<NavigationRail>(find.byType(NavigationRail))
              .selectedIndex,
          2,
        );
        expect(find.text('Count: 1'), findsOneWidget);
        expect(
          tester.element(find.byKey(const ValueKey('active-page'))),
          same(pageElement),
        );
        await tester.tap(find.text('To buy'));
        await tester.pumpAndSettle();
        await _resize(tester, const Size(768, 1024));
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          4,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Room cards adapt from one to two columns', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeGroupsProvider.overrideWith(_TestGroups.new),
          cleaningTasksForGroupProvider(_group.id).overrideWith(
            (ref) => Stream.value({
              'Kitchen': [const CleaningTask(name: 'Wash dishes')],
              'Bathroom': [const CleaningTask(name: 'Clean sink')],
            }),
          ),
        ],
        child: const MaterialApp(home: CleaningTasksPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Kitchen')).dx,
      closeTo(tester.getTopLeft(find.text('Bathroom')).dx, 1),
    );
    await _resize(tester, const Size(1024, 768));
    expect(
      tester.getTopLeft(find.text('Kitchen')).dy,
      closeTo(tester.getTopLeft(find.text('Bathroom')).dy, 1),
    );
    expect(
      tester.getTopLeft(find.text('Bathroom')).dx,
      greaterThan(tester.getTopLeft(find.text('Kitchen')).dx),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Calendar retains selected date, month view and holiday on resize',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      final day = ScheduleDates.dateOnly(DateTime.now());
      final dayKey = ScheduleDates.key(day);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeGroupsProvider.overrideWith(_TestGroups.new),
            currentUserIdProvider.overrideWithValue('a'),
            cleaningTasksForGroupProvider(_group.id).overrideWith(
              (ref) => Stream.value({
                'Kitchen': [const CleaningTask(name: 'Clean')],
              }),
            ),
            calendarGroupDataForGroupProvider(_group.id).overrideWith(
              (ref) => Stream.value(
                CalendarGroupData(
                  shifts: {
                    dayKey: [
                      const CleaningShift(
                        room: 'Kitchen',
                        assignedTo: 'Aurora',
                        assignedToUid: 'a',
                      ),
                    ],
                  },
                  members: const [GroupMember(uid: 'a', name: 'Aurora')],
                  absences: const {},
                ),
              ),
            ),
            for (final year in [day.year - 1, day.year, day.year + 1])
              italianHolidaysProvider(year).overrideWith(
                (ref) async => year == day.year ? {dayKey: 'Test holiday'} : {},
              ),
          ],
          child: const MaterialApp(home: SchedulePage()),
        ),
      );
      await tester.pumpAndSettle();
      final calendar = find.byType(ScheduleCalendar);
      expect(
        tester.getTopLeft(find.text('Kitchen')).dx,
        greaterThan(
          tester.getTopLeft(calendar).dx + tester.getSize(calendar).width,
        ),
      );
      expect(
        find.text(
          'Italian public holiday: Test holiday. Consider another day.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();
      await _resize(tester, const Size(390, 844));
      final selected = tester.widget<ScheduleCalendar>(calendar);
      expect(selected.monthView, isTrue);
      expect(ScheduleDates.key(selected.selectedDate), dayKey);
      expect(selected.holidays[dayKey], 'Test holiday');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Tablet shopping cards keep their original product indices', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    int? bought;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShoppingPendingList(
            items: const [
              ShoppingItem(name: 'Milk'),
              ShoppingItem(name: 'Old purchase', isBought: true),
              ShoppingItem(name: 'Pasta'),
            ],
            busy: false,
            onAdd: () {},
            onBuy: (index) => bought = index,
            onEdit: (_) {},
            onDelete: (_) {},
          ),
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.text('Milk')).dy,
      closeTo(tester.getTopLeft(find.text('Pasta')).dy, 1),
    );
    expect(find.text('Old purchase'), findsNothing);
    final pastaCard = find.ancestor(
      of: find.text('Pasta'),
      matching: find.byType(Card),
    );
    await tester.tap(
      find.descendant(of: pastaCard, matching: find.text('Register purchase')),
    );
    expect(bought, 2);
    await _resize(tester, const Size(390, 844));
    expect(
      tester.getTopLeft(find.text('Pasta')).dy,
      greaterThan(tester.getTopLeft(find.text('Milk')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Weather uses two panels without fetching again on resize', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    final service = _TestWeather();
    await tester.pumpWidget(
      MaterialApp(
        home: WeatherPage(location: 'Parma', service: service),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('5-Day Forecast')).dx,
      greaterThan(tester.getTopLeft(find.text('Parma')).dx),
    );
    await _resize(tester, const Size(390, 844));
    expect(
      tester.getTopLeft(find.text('5-Day Forecast')).dy,
      greaterThan(tester.getTopLeft(find.text('Parma')).dy),
    );
    expect(service.currentCalls, 1);
    expect(service.forecastCalls, 1);
    expect(tester.takeException(), isNull);
  });
}
