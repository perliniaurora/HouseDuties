import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/calendar_schedule.dart';
import '../models/cleaning_shift.dart';
import '../models/shift_exchange.dart';
import '../utils/shift_exchange_logic.dart';

class ShiftExchangeService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  ShiftExchangeService({FirebaseFirestore? db, FirebaseAuth? auth})
    : _db = db ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const ShiftExchangeException('Please sign in again.');
    }
    return uid;
  }

  DocumentReference<Map<String, dynamic>> _group(String id) =>
      _db.collection('groups').doc(id);

  CollectionReference<Map<String, dynamic>> _requests(String id) =>
      _group(id).collection('shiftExchanges');

  Stream<List<ShiftExchange>> watchIncoming(String groupId, String uid) {
    return _requests(groupId)
        .where('recipientUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          final result = [
            for (final doc in snapshot.docs)
              if (doc.data()['status'] == 'pending')
                ShiftExchange.fromJson(doc.id, doc.data()),
          ];
          result.sort((a, b) => a.offered.day.compareTo(b.offered.day));
          return result;
        });
  }

  Stream<List<ShiftExchange>> watchOutgoing(String groupId, String uid) {
    return _requests(groupId)
        .where('requesterUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
          final result = [
            for (final doc in snapshot.docs)
              ShiftExchange.fromJson(doc.id, doc.data()),
          ];
          result.sort((a, b) => a.offered.day.compareTo(b.offered.day));
          return result;
        });
  }

  Stream<ExchangeScheduleState?> watchSchedule(String groupId) {
    return _group(groupId)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final data = snapshot.data();
          if (data == null ||
              snapshot.metadata.isFromCache ||
              snapshot.metadata.hasPendingWrites ||
              data['calendarSchedule'] is! Map) {
            return null;
          }
          return ExchangeScheduleState(
            schedule: CalendarScheduleData.decode(data['calendarSchedule']),
            memberUids: _members(data),
            absences: _absences(data),
          );
        });
  }

  Set<String> _members(Map<String, dynamic> data) =>
      (data['memberUids'] as List? ?? const []).whereType<String>().toSet();

  Map<String, Set<String>> _absences(Map<String, dynamic> data) {
    final raw = data['absences'];
    if (raw is! Map) return {};
    return {
      for (final entry in raw.entries)
        if (entry.key is String && entry.value is List)
          entry.key as String: (entry.value as List)
              .whereType<String>()
              .toSet(),
    };
  }

  Map<String, dynamic> _rawCalendar(Map<String, dynamic> data) {
    final raw = data['calendarSchedule'];
    if (raw is! Map) {
      throw const ShiftExchangeException('Calendar not available.');
    }
    return Map<String, dynamic>.from(raw);
  }

  // Preserve every unrelated serialized shift and date. Refuse a malformed
  // day rather than writing to an index that might point to another shift.
  void _writeSlot(
    Map<String, dynamic> raw,
    DatedShiftsMap decoded,
    ExchangeSlot slot,
    CleaningShift replacement,
  ) {
    final rows = raw[slot.day];
    if (rows is! List || rows.length != decoded[slot.day]?.length) {
      throw const ShiftExchangeException('Calendar data changed. Try again.');
    }
    raw[slot.day] = [...rows]..[slot.index] = replacement.toJson();
  }

  Future<void> requestExchange(
    String groupId, {
    required ExchangeSlot offered,
    required ExchangeSlot requested,
  }) async {
    final uid = _uid;
    final group = _group(groupId);
    final requests = _requests(groupId);
    // Auto-generated IDs are used only as unique revision tokens.
    final offeredToken = requests.doc().id;
    final requestedToken = requests.doc().id;

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(group);
      final data = snapshot.data();
      if (data == null) {
        throw const ShiftExchangeException('Group not available.');
      }
      final raw = _rawCalendar(data);
      final schedule = CalendarScheduleData.decode(raw);
      ShiftExchangeLogic.checkSelection(schedule, offered);
      ShiftExchangeLogic.checkSelection(schedule, requested);
      ShiftExchangeLogic.validatePair(
        offered: offered,
        requested: requested,
        requesterUid: uid,
        memberUids: _members(data),
        absences: _absences(data),
        today: DateTime.now(),
      );

      ExchangeSlot tagged(ExchangeSlot slot, String token) => ExchangeSlot(
        day: slot.day,
        index: slot.index,
        shift: slot.shift.copyWith(
          exchangeRevision: slot.shift.exchangeRevision.isEmpty
              ? token
              : slot.shift.exchangeRevision,
        ),
      );
      final first = tagged(offered, offeredToken);
      final second = tagged(requested, requestedToken);

      // A repeated proposal for the same two immutable revisions is rejected.
      final id =
          '${first.shift.exchangeRevision}_${second.shift.exchangeRevision}';
      final requestRef = requests.doc(id);
      final previous = await transaction.get(requestRef);
      if (previous.exists) {
        throw const ShiftExchangeException(
          'An exchange for these exact shifts has already been requested.',
        );
      }
      final exchange = ShiftExchange(
        id: id,
        requesterUid: uid,
        recipientUid: second.shift.assignedToUid,
        offered: first,
        requested: second,
      );
      _writeSlot(raw, schedule, first, first.shift);
      _writeSlot(raw, schedule, second, second.shift);

      transaction.update(group, {
        'calendarSchedule': raw,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(requestRef, {
        ...exchange.toJson(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> respond(
    String groupId,
    String requestId, {
    required bool accept,
  }) async {
    final uid = _uid;
    final group = _group(groupId);
    final requestRef = _requests(groupId).doc(requestId);

    await _db.runTransaction<void>((transaction) async {
      final requestSnapshot = await transaction.get(requestRef);
      final groupSnapshot = await transaction.get(group);
      final rawRequest = requestSnapshot.data();
      final data = groupSnapshot.data();
      if (rawRequest == null || data == null) {
        throw const ShiftExchangeException('Exchange request not available.');
      }
      final exchange = ShiftExchange.fromJson(requestId, rawRequest);
      final members = _members(data);
      if (exchange.recipientUid != uid ||
          !members.contains(uid) ||
          exchange.status != 'pending') {
        throw const ShiftExchangeException(
          'This request has already been handled or is unavailable.',
        );
      }

      final raw = _rawCalendar(data);
      final schedule = CalendarScheduleData.decode(raw);
      final status = ShiftExchangeLogic.effectiveStatus(
        exchange,
        ExchangeScheduleState(
          schedule: schedule,
          memberUids: members,
          absences: _absences(data),
        ),
        DateTime.now(),
      );
      if (status != ExchangeStatus.pending) {
        throw const ShiftExchangeException(
          'This request is no longer available.',
        );
      }

      if (!accept) {
        transaction.update(requestRef, {
          'status': 'declined',
          'respondedAt': FieldValue.serverTimestamp(),
        });
        return;
      }

      final first = ShiftExchangeLogic.resolve(schedule, exchange.offered);
      final second = ShiftExchangeLogic.resolve(schedule, exchange.requested);
      if (second.shift.assignedToUid != uid) {
        throw const ShiftExchangeException('The assignment has changed.');
      }
      ShiftExchangeLogic.validatePair(
        offered: first,
        requested: second,
        requesterUid: exchange.requesterUid,
        memberUids: members,
        absences: _absences(data),
        today: DateTime.now(),
      );
      final swapped = ShiftExchangeLogic.swap(schedule, first, second);
      _writeSlot(raw, schedule, first, swapped[first.day]![first.index]);
      _writeSlot(raw, schedule, second, swapped[second.day]![second.index]);

      transaction.update(group, {
        'calendarSchedule': raw,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(requestRef, {
        'status': 'accepted',
        'respondedAt': FieldValue.serverTimestamp(),
        'acceptedOfferedIndex': first.index,
        'acceptedRequestedIndex': second.index,
      });
    });
  }
}
