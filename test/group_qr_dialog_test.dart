import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/screens/groups/dialogs/group_qr_dialog.dart';

void main() {
  testWidgets('Group QR dialog opens without layout errors', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => GroupQrDialog(
                  group: HomeGroup(
                    id: 'testGroup123',
                    name: 'Test Home',
                    location: 'Milan',
                  ),
                ),
              ),
              child: const Text('Open QR'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open QR'));
    await tester.pumpAndSettle();

    expect(find.byType(QrImageView), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.byType(GroupQrDialog), findsNothing);
  });
}
