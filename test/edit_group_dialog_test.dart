import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/screens/groups/dialogs/edit_group_dialog.dart';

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

InputDecoration decoration({required String labelText, String? hintText}) {
  return InputDecoration(labelText: labelText, hintText: hintText);
}

void main() {
  testWidgets('shows initial group name and location', (tester) async {
    await tester.pumpWidget(
      testApp(
        EditGroupDialog(
          initialName: 'House',
          initialLocation: 'Rome',
          fieldDecoration: decoration,
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Edit group'), findsOneWidget);
    expect(find.text('House'), findsOneWidget);
    expect(find.text('Rome'), findsOneWidget);
    expect(find.text('Group name'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
  });

  testWidgets('validates empty name and location', (tester) async {
    await tester.pumpWidget(
      testApp(
        EditGroupDialog(
          initialName: '',
          initialLocation: '',
          fieldDecoration: decoration,
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a name'), findsOneWidget);
    expect(find.text('Enter a location'), findsOneWidget);
    expect(find.text('Edit group'), findsOneWidget);
  });

  testWidgets('trims values and returns them when saved', (tester) async {
    Object? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showDialog(
                context: context,
                builder: (_) => EditGroupDialog(
                  initialName: 'Old name',
                  initialLocation: 'Old location',
                  fieldDecoration: decoration,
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

    await tester.enterText(find.byType(TextFormField).at(0), '  New house  ');
    await tester.enterText(find.byType(TextFormField).at(1), '  Milan  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(result, (name: 'New house', location: 'Milan'));
  });

  testWidgets('cancel closes the dialog without a result', (tester) async {
    Object? result = 'not closed';

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showDialog(
                context: context,
                builder: (_) => EditGroupDialog(
                  initialName: 'House',
                  initialLocation: 'Rome',
                  fieldDecoration: decoration,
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
