import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/app/app_theme.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/screens/schedule/widgets/calendar_color_dot.dart';
import 'package:house_duties/screens/schedule/widgets/schedule_calendar.dart';
import 'package:house_duties/screens/schedule/widgets/weekday_pill.dart';
import 'package:house_duties/utils/calendar_member_colors.dart';

const a = GroupMember(uid: 'a', name: 'Aurora');
const b = GroupMember(uid: 'b', name: 'Bianca');
const c = GroupMember(uid: 'c', name: 'Alessia');
const members = [a, b, c];
const first = CleaningShift(
  room: 'Kitchen',
  assignedTo: 'Aurora',
  assignedToUid: 'a',
);
const second = CleaningShift(
  room: 'Bathroom',
  assignedTo: 'Bianca',
  assignedToUid: 'b',
);
final monday = DateTime(2027, 1, 4);

void main() {
  for (final brightness in Brightness.values) {
    for (final month in [false, true]) {
      testWidgets(
        'Calendar tracks owners, reassignment and theme: $brightness month=$month',
        (tester) async {
          final theme = brightness == Brightness.dark
              ? AppTheme.dark
              : AppTheme.light;
          final colors = CalendarMemberColors.forMembers(members, brightness);

          Widget calendar(List<CleaningShift> shifts, Set<String> absent) =>
              MaterialApp(
                theme: theme,
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: Center(
                      child: SizedBox(
                        width: 320,
                        child: ScheduleCalendar(
                          selectedDate: monday,
                          today: monday,
                          monthView: month,
                          shiftsByDate: {'2027-01-04': shifts},
                          members: members,
                          absencesByDate: {'2027-01-04': absent},
                          onDateSelected: (_) {},
                          onViewChanged: (_) {},
                          onNavigate: (_) {},
                          onToday: () {},
                        ),
                      ),
                    ),
                  ),
                ),
              );

          Finder dot(String uid) => find.descendant(
            of: find.byKey(const ValueKey('2027-01-04')),
            matching: find.byKey(ValueKey('member:$uid')),
          );
          await tester.pumpWidget(calendar([first, second], {}));
          await tester.pumpAndSettle();
          expect(find.byType(WeekdayPill), findsWidgets);
          expect(tester.widget<CalendarColorDot>(dot('a')).color, colors['a']);
          expect(tester.widget<CalendarColorDot>(dot('b')).color, colors['b']);
          expect(find.text('Aurora'), findsOneWidget);
          expect(find.text('Bianca'), findsOneWidget);

          await tester.pumpWidget(
            calendar(
              [
                first.copyWith(assignedTo: 'Bianca', assignedToUid: 'b'),
                second,
              ],
              {'a'},
            ),
          );
          await tester.pumpAndSettle();
          expect(dot('a'), findsNothing);
          expect(tester.widget<CalendarColorDot>(dot('b')).color, colors['b']);
          expect(find.text('Aurora'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
