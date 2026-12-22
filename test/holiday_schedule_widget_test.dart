import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:house_duties/providers/holidays_provider.dart';
import 'package:house_duties/screens/schedule/add_shift_page.dart';
import 'package:house_duties/screens/schedule/dialogs/generate_shifts_dialog.dart';
import 'package:house_duties/screens/schedule/widgets/schedule_calendar.dart';
import 'package:house_duties/screens/schedule/widgets/weekday_pill.dart';
import 'package:house_duties/services/holiday_api.dart';
import 'package:house_duties/utils/shift_generator.dart';

void main() {
  for (final month in [false, true]) {
    testWidgets('Holiday is marked in calendar month=$month', (tester) async {
      final day = DateTime(2026, 12, 25);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ScheduleCalendar(
                selectedDate: day,
                today: day,
                monthView: month,
                shiftsByDate: const {},
                members: const [],
                absencesByDate: const {},
                holidays: const {'2026-12-25': 'Christmas Day'},
                onDateSelected: (_) {},
                onViewChanged: (_) {},
                onNavigate: (_) {},
                onToday: () {},
              ),
            ),
          ),
        ),
      );
      final tile = tester.widget<WeekdayPill>(
        find.byKey(const ValueKey('2026-12-25')),
      );
      expect(tile.holidayName, 'Christmas Day');
      expect(
        find.text('Underlined dates: Italian public holidays'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('manual shift shows a warning but can still be saved', (
    tester,
  ) async {
    final service = HolidayService(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode([
            {
              'date': '2026-12-25',
              'name': 'Christmas Day',
              'countryCode': 'IT',
              'nationalHoliday': true,
              'holidayTypes': ['Public'],
            },
          ]),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [holidayServiceProvider.overrideWithValue(service)],
        child: const MaterialApp(
          home: AddShiftPage(
            day: 'Friday, 25 December',
            dateKey: '2026-12-25',
            tasksByRoom: {},
            members: [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Italian public holiday: Christmas Day. Consider another day.'),
      findsOneWidget,
    );
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Save Shift'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('auto-generation captures optional holiday avoidance', (
    tester,
  ) async {
    ShiftGenerationConfig? config;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                config = await showDialog<ShiftGenerationConfig>(
                  context: context,
                  builder: (_) => GenerateShiftsDialog(
                    initialScope: ShiftGenerationScope.week,
                    selectedDate: DateTime(2099, 12, 25),
                    roommateCount: 2,
                    rooms: const ['Kitchen'],
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final option = find.widgetWithText(
      CheckboxListTile,
      'Avoid Italian public holidays',
    );
    expect(tester.widget<CheckboxListTile>(option).value, isFalse);
    await tester.tap(option);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generate'));
    await tester.pumpAndSettle();
    expect(config?.avoidItalianHolidays, isTrue);
  });
}
