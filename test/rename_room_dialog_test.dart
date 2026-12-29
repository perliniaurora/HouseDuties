import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/screens/cleaning/dialogs/rename_room_dialog.dart';

void main() {
  Future<void> showRenameDialog(
    WidgetTester tester, {
    String initialName = 'Kitchen',
    bool isTask = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                final result = await showDialog<String>(
                  context: context,
                  builder: (_) => RenameRoomDialog(
                    initialName: initialName,
                    isTask: isTask,
                  ),
                );
                // Il risultato viene mostrato per poterlo verificare.
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(result ?? 'cancelled')),
                  );
                }
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows room title and initial name', (tester) async {
    await showRenameDialog(tester);

    expect(find.text('Rename room'), findsOneWidget);
    expect(find.text('New room name'), findsOneWidget);
    expect(find.text('Kitchen'), findsOneWidget);
  });

  testWidgets('shows task title and initial name', (tester) async {
    await showRenameDialog(tester, isTask: true, initialName: 'Wash dishes');

    expect(find.text('Rename task'), findsOneWidget);
    expect(find.text('New task name'), findsOneWidget);
    expect(find.text('Wash dishes'), findsOneWidget);
  });

  testWidgets('saves trimmed room name', (tester) async {
    await showRenameDialog(tester);

    await tester.enterText(find.byType(TextField), '  Bathroom  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Bathroom'), findsOneWidget);
    expect(find.text('  Bathroom  '), findsNothing);
  });

  testWidgets('submits trimmed name with keyboard action', (tester) async {
    await showRenameDialog(tester, initialName: 'Old task', isTask: true);

    await tester.enterText(find.byType(TextField), '  New task  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('New task'), findsOneWidget);
    expect(find.text('  New task  '), findsNothing);
  });

  testWidgets('returns null when Cancel is tapped', (tester) async {
    await showRenameDialog(tester);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('cancelled'), findsOneWidget);
    expect(find.text('Rename room'), findsNothing);
  });
}
