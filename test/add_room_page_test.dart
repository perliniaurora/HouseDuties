import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/screens/cleaning/add_room_page.dart';

class TestHome extends StatefulWidget {
  const TestHome({super.key});

  @override
  State<TestHome> createState() => _TestHomeState();
}

class _TestHomeState extends State<TestHome> {
  String? savedRoom;

  Future<void> openAddRoom() async {
    final result = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const AddRoomPage()));

    if (!mounted) return;

    setState(() {
      savedRoom = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Text('Saved room: ${savedRoom ?? 'none'}'),
          ElevatedButton(
            onPressed: openAddRoom,
            child: const Text('Open Add Room'),
          ),
        ],
      ),
    );
  }
}

void main() {
  group('AddRoomPage', () {
    testWidgets('shows the room form correctly', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: TestHome()));

      await tester.tap(find.text('Open Add Room'));
      await tester.pumpAndSettle();

      expect(find.text('Add Room'), findsOneWidget);
      expect(find.text('Enter the name of the new room.'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Room name'), findsOneWidget);
      expect(find.text('Save Room'), findsOneWidget);
    });

    testWidgets('does not close when the room name is empty', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: TestHome()));

      await tester.tap(find.text('Open Add Room'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Room'));
      await tester.pumpAndSettle();

      expect(find.text('Add Room'), findsOneWidget);
    });

    testWidgets('saves the trimmed room name', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: TestHome()));

      await tester.tap(find.text('Open Add Room'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '  Bedroom  ');

      await tester.tap(find.text('Save Room'));
      await tester.pumpAndSettle();

      expect(find.text('Saved room: Bedroom'), findsOneWidget);
      expect(find.text('Add Room'), findsNothing);
    });

    testWidgets('saves the room when the keyboard action is submitted', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: TestHome()));

      await tester.tap(find.text('Open Add Room'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Kitchen');

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('Saved room: Kitchen'), findsOneWidget);
      expect(find.text('Add Room'), findsNothing);
    });
  });
}
