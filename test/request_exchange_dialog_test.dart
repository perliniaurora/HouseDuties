import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shift_exchange.dart';
import 'package:house_duties/screens/schedule/dialogs/request_exchange_dialog.dart';

final offered = ExchangeSlot(
  day: '2027-01-04',
  index: 0,
  shift: const CleaningShift(
    room: 'Kitchen',
    task: 'Clean floor',
    assignedTo: 'Me',
    assignedToUid: 'me',
  ),
);

final candidate = ExchangeSlot(
  day: '2027-01-05',
  index: 1,
  shift: const CleaningShift(
    room: 'Bathroom',
    task: 'Clean mirror',
    assignedTo: 'Roommate',
    assignedToUid: 'roommate',
  ),
);

Widget testApp(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showDialog(context: context, builder: (_) => child),
          child: const Text('Open'),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows offered shift and roommate selector', (tester) async {
    await tester.pumpWidget(
      testApp(
        RequestExchangeDialog(
          offered: offered,
          candidates: [candidate],
          members: const [GroupMember(uid: 'roommate', name: 'Roommate')],
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Request exchange'), findsOneWidget);
    expect(find.text('Your shift'), findsOneWidget);
    expect(find.text('Kitchen – Clean floor'), findsOneWidget);
    expect(find.text('Select a roommate'), findsOneWidget);
    expect(find.text('Send request'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Send request'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('selecting a roommate displays their available shifts', (
    tester,
  ) async {
    await tester.pumpWidget(
      testApp(
        RequestExchangeDialog(
          offered: offered,
          candidates: [candidate],
          members: const [GroupMember(uid: 'roommate', name: 'Roommate')],
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Roommate').last);
    await tester.pumpAndSettle();

    expect(find.text('Choose their shift'), findsOneWidget);
    expect(find.text('Bathroom – Clean mirror'), findsOneWidget);
    expect(find.text('Send request'), findsOneWidget);
  });

  testWidgets('selecting a shift returns it when request is sent', (
    tester,
  ) async {
    ExchangeSlot? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showDialog<ExchangeSlot>(
                context: context,
                builder: (_) => RequestExchangeDialog(
                  offered: offered,
                  candidates: [candidate],
                  members: const [
                    GroupMember(uid: 'roommate', name: 'Roommate'),
                  ],
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Roommate').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bathroom – Clean mirror'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Send request'),
          )
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();

    expect(result, same(candidate));
  });

  testWidgets('cancel closes the dialog without a selected shift', (
    tester,
  ) async {
    ExchangeSlot? result = candidate;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showDialog<ExchangeSlot>(
                context: context,
                builder: (_) => RequestExchangeDialog(
                  offered: offered,
                  candidates: [candidate],
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(result, isNull);
  });
}
