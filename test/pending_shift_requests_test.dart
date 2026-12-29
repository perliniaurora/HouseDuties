import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_data.dart';
import 'package:house_duties/models/shift_exchange.dart';
import 'package:house_duties/providers/group_members_provider.dart';
import 'package:house_duties/providers/service_providers.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/providers/shift_exchange_provider.dart';
import 'package:house_duties/screens/home/widgets/pending_shift_requests.dart';
import 'package:house_duties/services/shift_exchange_service.dart';
import 'package:house_duties/utils/shift_exchange_logic.dart';
import 'package:house_duties/utils/schedule_dates.dart';

const groupId = 'group-1';
const requesterUid = 'user-a';
const recipientUid = 'user-b';

class FakeShiftExchangeService extends ShiftExchangeService {
  FakeShiftExchangeService()
      : super(
          db: FakeFirebaseFirestore(),
          auth: MockFirebaseAuth(signedIn: false),
        );
  List<ShiftExchange> incoming = [];
  List<ShiftExchange> outgoing = [];
  ExchangeScheduleState? schedule;
  Object? incomingError;
  Object? outgoingError;
  String? respondedRequestId;
  bool? accepted;

  @override
  Stream<List<ShiftExchange>> watchIncoming(String groupId, String uid) {
    if (incomingError != null) return Stream.error(incomingError!);
    return Stream.value(incoming);
  }

  @override
  Stream<List<ShiftExchange>> watchOutgoing(String groupId, String uid) {
    if (outgoingError != null) return Stream.error(outgoingError!);
    return Stream.value(outgoing);
  }

  @override
  Stream<ExchangeScheduleState?> watchSchedule(String groupId) {
    return Stream.value(schedule);
  }

  @override
  Future<void> respond(
    String groupId,
    String requestId, {
    required bool accept,
  }) async {
    respondedRequestId = requestId;
    accepted = accept;
  }
}

class FakeGroupMembersNotifier extends GroupMembersNotifier {
  @override
  GroupMembersMap build() => {};
}

void main() {
  late FakeShiftExchangeService service;
  late String offeredDay;
  late String requestedDay;
  late ShiftExchange request;

  CleaningShift makeShift({
    required String task,
    required String uid,
    required String name,
    required String revision,
  }) {
    return CleaningShift(
      task: task,
      room: 'Kitchen',
      assignedTo: name,
      assignedToUid: uid,
      exchangeRevision: revision,
    );
  }

  setUp(() {
    service = FakeShiftExchangeService();

    offeredDay = ScheduleDates.key(
      DateTime.now().add(const Duration(days: 5)),
    );
    requestedDay = ScheduleDates.key(
      DateTime.now().add(const Duration(days: 7)),
    );

    final offeredShift = makeShift(
      task: 'Clean kitchen',
      uid: requesterUid,
      name: 'Aurora',
      revision: 'revision-a',
    );
    final requestedShift = makeShift(
      task: 'Clean bathroom',
      uid: recipientUid,
      name: 'Bianca',
      revision: 'revision-b',
    );

    request = ShiftExchange(
      id: 'request-1',
      requesterUid: requesterUid,
      recipientUid: recipientUid,
      offered: ExchangeSlot(
        day: offeredDay,
        index: 0,
        shift: offeredShift,
      ),
      requested: ExchangeSlot(
        day: requestedDay,
        index: 0,
        shift: requestedShift,
      ),
    );

    service.schedule = ExchangeScheduleState(
      schedule: {
        offeredDay: [offeredShift],
        requestedDay: [requestedShift],
      },
      memberUids: {requesterUid, recipientUid},
      absences: {},
    );
  });

  Widget buildSubject() {
    return ProviderScope(
      overrides: [
        shiftExchangeServiceProvider.overrideWith((ref) => service),
        currentUserIdProvider.overrideWithValue(recipientUid),
        groupMembersProvider.overrideWith(
          () => FakeGroupMembersNotifier(),
        ),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: PendingShiftRequests(groupId: groupId),
        ),
      ),
    );
  }

  testWidgets('shows an empty state when there are no incoming requests', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('No pending shift exchanges.'), findsOneWidget);
  });

  testWidgets('shows an error when incoming requests cannot load', (
    tester,
  ) async {
    service.incomingError = Exception('Network error');

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(
      find.text('Unable to load exchange requests.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('shows the incoming request and its response buttons', (
    tester,
  ) async {
    service.incoming = [request];

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Kitchen – Clean kitchen'), findsOneWidget);
    expect(find.text('Kitchen – Clean bathroom'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
  });

  testWidgets('accepts an incoming request', (tester) async {
    service.incoming = [request];

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();

    expect(service.respondedRequestId, request.id);
    expect(service.accepted, isTrue);
    expect(find.text('Shift exchange accepted.'), findsOneWidget);
  });

  testWidgets('declines an incoming request', (tester) async {
    service.incoming = [request];

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();

    expect(service.respondedRequestId, request.id);
    expect(service.accepted, isFalse);
    expect(find.text('Request declined.'), findsOneWidget);
  });

  testWidgets('shows outgoing requests in the sent section', (
    tester,
  ) async {
    service.outgoing = [
      ShiftExchange(
        id: 'sent-1',
        requesterUid: requesterUid,
        recipientUid: recipientUid,
        offered: request.offered,
        requested: request.requested,
        status: 'accepted',
      ),
    ];

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Sent requests'), findsOneWidget);
    expect(find.text('Accepted'), findsOneWidget);
  });

  testWidgets('shows an error when outgoing requests cannot load', (
    tester,
  ) async {
    service.outgoingError = Exception('Network error');

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Could not load sent requests. Retry'), findsOneWidget);
  });
}
