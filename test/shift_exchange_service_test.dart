import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/shift_exchange.dart';
import 'package:house_duties/services/shift_exchange_service.dart';
import 'package:house_duties/utils/shift_exchange_logic.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;
  late ShiftExchangeService service;

  const requesterUid = 'user-a';
  const recipientUid = 'user-b';
  const groupId = 'group-1';

  const offeredDay = '2027-01-05';
  const requestedDay = '2027-01-07';

  CleaningShift shift({
    required String task,
    required String assignedTo,
    required String assignedToUid,
    String revision = '',
    bool completed = false,
  }) {
    return CleaningShift(
      task: task,
      room: 'Kitchen',
      assignedTo: assignedTo,
      assignedToUid: assignedToUid,
      isCompleted: completed,
      exchangeRevision: revision,
    );
  }

  Map<String, dynamic> calendar({
    String firstRevision = '',
    String secondRevision = '',
    bool firstCompleted = false,
    bool secondCompleted = false,
  }) {
    return {
      offeredDay: [
        shift(
          task: 'Clean kitchen',
          assignedTo: 'Aurora',
          assignedToUid: requesterUid,
          revision: firstRevision,
          completed: firstCompleted,
        ).toJson(),
      ],
      requestedDay: [
        shift(
          task: 'Clean bathroom',
          assignedTo: 'Bianca',
          assignedToUid: recipientUid,
          revision: secondRevision,
          completed: secondCompleted,
        ).toJson(),
      ],
    };
  }

  Future<void> createGroup({
    List<String> members = const [requesterUid, recipientUid],
    Map<String, dynamic>? schedule,
    Map<String, dynamic>? extra,
  }) async {
    await firestore.collection('groups').doc(groupId).set({
      'memberUids': members,
      'absences': {},
      'calendarSchedule': schedule ?? calendar(),
      ...?extra,
    });
  }

  ExchangeSlot offeredSlot({String revision = ''}) {
    return ExchangeSlot(
      day: offeredDay,
      index: 0,
      shift: shift(
        task: 'Clean kitchen',
        assignedTo: 'Aurora',
        assignedToUid: requesterUid,
        revision: revision,
      ),
    );
  }

  ExchangeSlot requestedSlot({String revision = ''}) {
    return ExchangeSlot(
      day: requestedDay,
      index: 0,
      shift: shift(
        task: 'Clean bathroom',
        assignedTo: 'Bianca',
        assignedToUid: recipientUid,
        revision: revision,
      ),
    );
  }

  setUp(() {
    firestore = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(
      mockUser: MockUser(uid: requesterUid),
      signedIn: true,
    );
    service = ShiftExchangeService(db: firestore, auth: auth);
  });

  group('ShiftExchangeService - requestExchange', () {
    test('creates an exchange request and tags both calendar shifts', () async {
      await createGroup();

      await service.requestExchange(
        groupId,
        offered: offeredSlot(),
        requested: requestedSlot(),
      );

      final group = await firestore.collection('groups').doc(groupId).get();
      final savedCalendar = Map<String, dynamic>.from(
        group.data()!['calendarSchedule'] as Map,
      );

      final first = Map<String, dynamic>.from(
        (savedCalendar[offeredDay] as List).single as Map,
      );
      final second = Map<String, dynamic>.from(
        (savedCalendar[requestedDay] as List).single as Map,
      );

      expect(first['exchangeRevision'], isNotEmpty);
      expect(second['exchangeRevision'], isNotEmpty);

      final requests = await firestore
          .collection('groups')
          .doc(groupId)
          .collection('shiftExchanges')
          .get();

      expect(requests.docs, hasLength(1));
      expect(requests.docs.single.data()['requesterUid'], requesterUid);
      expect(requests.docs.single.data()['recipientUid'], recipientUid);
      expect(requests.docs.single.data()['status'], 'pending');
    });

    test('rejects a request when the group does not exist', () async {
      await expectLater(
        service.requestExchange(
          groupId,
          offered: offeredSlot(),
          requested: requestedSlot(),
        ),
        throwsA(isA<ShiftExchangeException>()),
      );
    });

    test('rejects a request from an unauthenticated user', () async {
      await createGroup();

      final unauthenticatedService = ShiftExchangeService(
        db: firestore,
        auth: MockFirebaseAuth(signedIn: false),
      );

      await expectLater(
        unauthenticatedService.requestExchange(
          groupId,
          offered: offeredSlot(),
          requested: requestedSlot(),
        ),
        throwsA(isA<ShiftExchangeException>()),
      );
    });

    test('rejects a requester who is no longer a group member', () async {
      await createGroup(members: [recipientUid]);

      await expectLater(
        service.requestExchange(
          groupId,
          offered: offeredSlot(),
          requested: requestedSlot(),
        ),
        throwsA(isA<ShiftExchangeException>()),
      );
    });

    test('rejects a missing calendar', () async {
      await createGroup(extra: {'calendarSchedule': null});

      await expectLater(
        service.requestExchange(
          groupId,
          offered: offeredSlot(),
          requested: requestedSlot(),
        ),
        throwsA(isA<ShiftExchangeException>()),
      );
    });

    test('rejects a completed shift', () async {
      await createGroup(schedule: calendar(firstCompleted: true));

      await expectLater(
        service.requestExchange(
          groupId,
          offered: offeredSlot(),
          requested: requestedSlot(),
        ),
        throwsA(isA<ShiftExchangeException>()),
      );
    });
  });

  group('ShiftExchangeService - respond', () {
    Future<String> createPendingRequest() async {
      const firstRevision = 'revision-a';
      const secondRevision = 'revision-b';

      final offered = offeredSlot(revision: firstRevision);
      final requested = requestedSlot(revision: secondRevision);

      await firestore.collection('groups').doc(groupId).update({
        'calendarSchedule': calendar(
          firstRevision: firstRevision,
          secondRevision: secondRevision,
        ),
      });

      final exchange = ShiftExchange(
        id: '${firstRevision}_$secondRevision',
        requesterUid: requesterUid,
        recipientUid: recipientUid,
        offered: offered,
        requested: requested,
      );

      await firestore
          .collection('groups')
          .doc(groupId)
          .collection('shiftExchanges')
          .doc(exchange.id)
          .set(exchange.toJson());

      return exchange.id;
    }

    test('declines a pending request without changing the calendar', () async {
      await createGroup();
      final requestId = await createPendingRequest();

      final recipientService = ShiftExchangeService(
        db: firestore,
        auth: MockFirebaseAuth(
          mockUser: MockUser(uid: recipientUid),
          signedIn: true,
        ),
      );

      await recipientService.respond(groupId, requestId, accept: false);

      final request = await firestore
          .collection('groups')
          .doc(groupId)
          .collection('shiftExchanges')
          .doc(requestId)
          .get();

      expect(request.data()!['status'], 'declined');

      final group = await firestore.collection('groups').doc(groupId).get();
      final savedCalendar = Map<String, dynamic>.from(
        group.data()!['calendarSchedule'] as Map,
      );

      final first = Map<String, dynamic>.from(
        (savedCalendar[offeredDay] as List).single as Map,
      );

      expect(first['assignedToUid'], requesterUid);
    });

    test('accepts a pending request and swaps the two assignments', () async {
      await createGroup();
      final requestId = await createPendingRequest();

      final recipientService = ShiftExchangeService(
        db: firestore,
        auth: MockFirebaseAuth(
          mockUser: MockUser(uid: recipientUid),
          signedIn: true,
        ),
      );

      await recipientService.respond(groupId, requestId, accept: true);

      final request = await firestore
          .collection('groups')
          .doc(groupId)
          .collection('shiftExchanges')
          .doc(requestId)
          .get();

      expect(request.data()!['status'], 'accepted');

      final group = await firestore.collection('groups').doc(groupId).get();
      final savedCalendar = Map<String, dynamic>.from(
        group.data()!['calendarSchedule'] as Map,
      );

      final first = Map<String, dynamic>.from(
        (savedCalendar[offeredDay] as List).single as Map,
      );
      final second = Map<String, dynamic>.from(
        (savedCalendar[requestedDay] as List).single as Map,
      );

      expect(first['assignedToUid'], recipientUid);
      expect(second['assignedToUid'], requesterUid);
      expect(first['exchangeRevision'], isNull);
      expect(second['exchangeRevision'], isNull);
    });

    test('rejects a response from a user other than the recipient', () async {
      await createGroup();
      final requestId = await createPendingRequest();

      await expectLater(
        service.respond(groupId, requestId, accept: false),
        throwsA(isA<ShiftExchangeException>()),
      );
    });

    test('rejects a response to a request that does not exist', () async {
      await createGroup();

      final recipientService = ShiftExchangeService(
        db: firestore,
        auth: MockFirebaseAuth(
          mockUser: MockUser(uid: recipientUid),
          signedIn: true,
        ),
      );

      await expectLater(
        recipientService.respond(groupId, 'missing-request', accept: false),
        throwsA(isA<ShiftExchangeException>()),
      );
    });

    test(
      'rejects a response when the recipient is no longer a member',
      () async {
        await createGroup(members: [requesterUid]);
        final requestId = await createPendingRequest();

        final recipientService = ShiftExchangeService(
          db: firestore,
          auth: MockFirebaseAuth(
            mockUser: MockUser(uid: recipientUid),
            signedIn: true,
          ),
        );

        await expectLater(
          recipientService.respond(groupId, requestId, accept: false),
          throwsA(isA<ShiftExchangeException>()),
        );
      },
    );

    test('rejects a response from an unauthenticated user', () async {
      await createGroup();
      final requestId = await createPendingRequest();

      final unauthenticatedService = ShiftExchangeService(
        db: firestore,
        auth: MockFirebaseAuth(signedIn: false),
      );

      await expectLater(
        unauthenticatedService.respond(groupId, requestId, accept: false),
        throwsA(isA<ShiftExchangeException>()),
      );
    });
  });

  group('ShiftExchangeService - watchSchedule', () {
    test('returns the decoded schedule, members and absences', () async {
      await createGroup(
        extra: {
          'absences': {
            offeredDay: [recipientUid],
          },
        },
      );

      final result = await service.watchSchedule(groupId).first;

      expect(result, isNotNull);
      expect(result!.memberUids, {requesterUid, recipientUid});
      expect(result.absences[offeredDay], {recipientUid});
      expect(result.schedule.keys, containsAll([offeredDay, requestedDay]));
    });

    test('returns null when the group does not exist', () async {
      final result = await service.watchSchedule(groupId).first;

      expect(result, isNull);
    });

    test('returns null when the calendar data is invalid', () async {
      await createGroup(extra: {'calendarSchedule': 'invalid'});

      final result = await service.watchSchedule(groupId).first;

      expect(result, isNull);
    });
  });

  group('ShiftExchangeService - request streams', () {
    test('watchIncoming returns only pending requests in day order', () async {
      await createGroup();

      final requests = firestore
          .collection('groups')
          .doc(groupId)
          .collection('shiftExchanges');

      final later = ShiftExchange(
        id: 'later',
        requesterUid: requesterUid,
        recipientUid: recipientUid,
        offered: requestedSlot(),
        requested: offeredSlot(),
      );

      final earlier = ShiftExchange(
        id: 'earlier',
        requesterUid: requesterUid,
        recipientUid: recipientUid,
        offered: offeredSlot(),
        requested: requestedSlot(),
      );

      await requests.doc('later').set(later.toJson());
      await requests.doc('declined').set({
        ...earlier.toJson(),
        'status': 'declined',
      });
      await requests.doc('earlier').set(earlier.toJson());

      final result = await service.watchIncoming(groupId, recipientUid).first;

      expect(result, hasLength(2));
      expect(result.first.id, 'earlier');
      expect(result.last.id, 'later');
    });

    test(
      'watchOutgoing includes handled requests and sorts by offered day',
      () async {
        await createGroup();

        final requests = firestore
            .collection('groups')
            .doc(groupId)
            .collection('shiftExchanges');

        final later = ShiftExchange(
          id: 'later',
          requesterUid: requesterUid,
          recipientUid: recipientUid,
          offered: requestedSlot(),
          requested: offeredSlot(),
        );

        final earlier = ShiftExchange(
          id: 'earlier',
          requesterUid: requesterUid,
          recipientUid: recipientUid,
          offered: offeredSlot(),
          requested: requestedSlot(),
        );

        await requests.doc('later').set(later.toJson());
        await requests.doc('earlier').set({
          ...earlier.toJson(),
          'status': 'declined',
        });

        final result = await service.watchOutgoing(groupId, requesterUid).first;

        expect(result, hasLength(2));
        expect(result.first.id, 'earlier');
        expect(result.last.id, 'later');
        expect(result.first.status, 'declined');
      },
    );
  });
}
