import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/screens/schedule/dialogs/absences_dialog.dart';

void main() {
  const uid = 'user-1';

  Future<void> showAbsencesDialog(
    WidgetTester tester, {
    Map<String, Set<String>> absences = const {},
    Future<void> Function(DateTime, DateTime)? onAddRange,
    Future<void> Function(String)? onRemoveOwnDate,
    Future<void> Function(DateTime?, DateTime?, List<String>)? onSaveChanges,
    DateTime? initialDate,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AbsencesDialog(
                  currentUid: uid,
                  absencesByDate: absences,
                  onAddRange: onAddRange ?? (_, _) async {},
                  onRemoveOwnDate: onRemoveOwnDate ?? (_) async {},
                  onSaveChanges: onSaveChanges,
                  initialDate: initialDate,
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows empty state when there are no upcoming absences', (
    tester,
  ) async {
    await showAbsencesDialog(tester);

    expect(find.text('Absences & vacations'), findsOneWidget);
    expect(find.text('No upcoming absences.'), findsOneWidget);
  });

  testWidgets('shows only current user upcoming absences', (tester) async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final futureKey =
        '${tomorrow.year.toString().padLeft(4, '0')}-'
        '${tomorrow.month.toString().padLeft(2, '0')}-'
        '${tomorrow.day.toString().padLeft(2, '0')}';

    await showAbsencesDialog(
      tester,
      absences: {
        futureKey: {uid},
        '2020-01-01': {uid},
        '2027-01-01': {'another-user'},
      },
    );

    expect(find.byKey(ValueKey(futureKey)), findsOneWidget);
    expect(find.text('No upcoming absences.'), findsNothing);
    expect(find.byKey(const ValueKey('2020-01-01')), findsNothing);
    expect(find.byKey(const ValueKey('2027-01-01')), findsNothing);
  });

  testWidgets('saves the default period through onAddRange', (tester) async {
    DateTime? savedStart;
    DateTime? savedEnd;

    await showAbsencesDialog(
      tester,
      onAddRange: (start, end) async {
        savedStart = start;
        savedEnd = end;
      },
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(savedStart, isNotNull);
    expect(savedEnd, isNotNull);
    expect(savedStart, savedEnd);
    expect(find.text('Absences & vacations'), findsNothing);
  });

  testWidgets('uses onSaveChanges when provided', (tester) async {
    DateTime? start;
    DateTime? end;
    List<String>? removed;

    await showAbsencesDialog(
      tester,
      onSaveChanges: (s, e, keys) async {
        start = s;
        end = e;
        removed = keys;
      },
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(start, isNotNull);
    expect(end, isNotNull);
    expect(removed, isEmpty);
  });

  testWidgets('displays an error when saving fails', (tester) async {
    await showAbsencesDialog(
      tester,
      onAddRange: (_, _) async {
        throw Exception('Save failed');
      },
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not save changes. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Absences & vacations'), findsOneWidget);
  });

  testWidgets('cancels absence deletion when Cancel is tapped', (tester) async {
    const dateKey = '2027-01-05';

    await showAbsencesDialog(
      tester,
      absences: {
        dateKey: {uid},
      },
    );

    await tester.tap(find.byTooltip('Delete absence'));
    await tester.pumpAndSettle();

    expect(find.text('Remove absence?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Remove absence?'), findsNothing);
    expect(find.byKey(const ValueKey(dateKey)), findsOneWidget);
  });

  testWidgets('removes an absence after confirmation and saves it', (
    tester,
  ) async {
    const dateKey = '2027-01-05';
    List<String>? removedKeys;

    await showAbsencesDialog(
      tester,
      absences: {
        dateKey: {uid},
      },
      onSaveChanges: (start, end, keys) async {
        expect(start, isNull);
        expect(end, isNull);
        removedKeys = keys;
      },
    );

    await tester.tap(find.byTooltip('Delete absence'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey(dateKey)), findsNothing);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(removedKeys, [dateKey]);
    expect(find.text('Absences & vacations'), findsNothing);
  });

  testWidgets('calls removal callback when saving without onSaveChanges', (
    tester,
  ) async {
    const dateKey = '2027-01-05';
    final removedKeys = <String>[];

    await showAbsencesDialog(
      tester,
      absences: {
        dateKey: {uid},
      },
      onRemoveOwnDate: (key) async {
        removedKeys.add(key);
      },
    );

    await tester.tap(find.byTooltip('Delete absence'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(removedKeys, [dateKey]);
    expect(find.text('Absences & vacations'), findsNothing);
  });

  testWidgets('closes the dialog when Close is tapped', (tester) async {
    await showAbsencesDialog(tester);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.text('Absences & vacations'), findsNothing);
  });
}
