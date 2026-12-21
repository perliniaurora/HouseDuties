import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/calendar_schedule.dart';
import '../models/cleaning_shift.dart';
import '../models/cleaning_task.dart';
import '../models/group_data.dart';
import '../models/group_member.dart';
import '../models/home_group.dart';
import '../models/house_activity.dart';
import '../models/shopping_item.dart';
import '../models/shopping_purchase.dart';
import '../models/shopping_repayment.dart';
import '../utils/absence_shift_adjustment.dart';
import '../utils/schedule_dates.dart';
import '../utils/shift_generator.dart';
import '../utils/shopping_balance_calculator.dart';

import 'house_activity_service.dart';

typedef FirestoreDocMap = Map<String, dynamic>;
typedef FirestoreColRef = CollectionReference<FirestoreDocMap>;
typedef FirestoreDocRef = DocumentReference<FirestoreDocMap>;

class GroupSyncService {
  final FirebaseFirestore _db;

  GroupSyncService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  FirestoreColRef get _groupsCol => _db.collection('groups');

  FirestoreDocRef _groupDoc(String groupId) => _groupsCol.doc(groupId);

  Stream<List<HouseActivity>> watchHouseActivity(String groupId) {
    return HouseActivityService.watch(_groupDoc(groupId));
  }

  Stream<List<HomeGroup>> watchGroupsForUser(String uid) {
    final knownGroupIds = <String>{};

    return _groupsCol
        .where('memberUids', arrayContains: uid)
        .snapshots(includeMetadataChanges: true)
        .where(
          (snapshot) =>
              !snapshot.metadata.isFromCache &&
              !snapshot.metadata.hasPendingWrites,
        )
        .map((snapshot) {
          final groups = snapshot.docs
              .where(
                (doc) =>
                    !doc.metadata.hasPendingWrites ||
                    knownGroupIds.contains(doc.id),
              )
              .map((doc) {
                final data = doc.data();
                return HomeGroup(
                  id: doc.id,
                  name: data['name'] as String? ?? '',
                  location: data['location'] as String? ?? '',
                );
              })
              .toList();

          knownGroupIds
            ..clear()
            ..addAll(groups.map((group) => group.id));

          return groups;
        });
  }

  Future<HomeGroup> createGroup({
    required String uid,
    required String name,
    required String location,
    String? creatorDisplayName,
  }) async {
    final docRef = _groupsCol.doc();
    final cleanName = creatorDisplayName?.trim() ?? '';

    final initialRoommates = <String>[if (cleanName.isNotEmpty) cleanName];

    final initialMemberNames = <String, String>{
      uid: cleanName.isNotEmpty ? cleanName : uid,
    };

    await docRef.set({
      'name': name.trim(),
      'location': location.trim(),
      'ownerId': uid,
      'memberUids': [uid],
      'memberNames': initialMemberNames,
      'roommates': initialRoommates,
      'cleaningTasks': {
        for (final entry in initialCleaningTasks().entries)
          entry.key: entry.value.map((task) => task.toJson()).toList(),
      },
      'shoppingList': <dynamic>[],
      'calendarSchedule': <String, dynamic>{},
      'weeklySchedule': {
        for (final entry in initialWeeklySchedule().entries)
          entry.key: entry.value.map((s) => s.toJson()).toList(),
      },
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return HomeGroup(
      id: docRef.id,
      name: name.trim(),
      location: location.trim(),
    );
  }

  Future<void> updateGroup({
    required String groupId,
    required String name,
    required String location,
  }) async {
    final trimmedId = groupId.trim();
    final trimmedName = name.trim();
    final trimmedLocation = location.trim();
    if (trimmedId.isEmpty || trimmedName.isEmpty || trimmedLocation.isEmpty) {
      return;
    }

    await _groupDoc(trimmedId).update({
      'name': trimmedName,
      'location': trimmedLocation,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteGroup(String groupId) async {
    final trimmedId = groupId.trim();
    if (trimmedId.isEmpty) return;

    await _groupDoc(trimmedId).delete();
  }

  Future<bool> joinGroupById({
    required String groupId,
    required String uid,
    String? displayName,
  }) async {
    final trimmedId = groupId.trim();

    if (trimmedId.isEmpty || trimmedId.contains('/')) {
      return false;
    }

    try {
      final docRef = _groupDoc(trimmedId);
      final cleanName = displayName?.trim() ?? '';

      final updates = <String, dynamic>{
        'memberUids': FieldValue.arrayUnion([uid]),
        'memberNames.$uid': cleanName.isNotEmpty ? cleanName : uid,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (cleanName.isNotEmpty) {
        updates['roommates'] = FieldValue.arrayUnion([cleanName]);
      }

      await docRef.update(updates);

      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> upsertMember({
    required String groupId,
    required String uid,
    required String displayName,
    required bool includeInMemberUids,
  }) async {
    final cleanName = displayName.trim();
    if (groupId.isEmpty || uid.isEmpty || cleanName.isEmpty) return;

    final updates = <String, dynamic>{
      'memberNames.$uid': cleanName,
      'roommates': FieldValue.arrayUnion([cleanName]),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (includeInMemberUids) {
      updates['memberUids'] = FieldValue.arrayUnion([uid]);
    }

    await _groupDoc(groupId).update(updates);
  }

  Future<void> removeMemberFromGroup({
    required String groupId,
    required String uid,
    required String displayName,
  }) async {
    final updates = <String, dynamic>{
      'memberUids': FieldValue.arrayRemove([uid]),
      'memberNames.$uid': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (displayName.trim().isNotEmpty) {
      updates['roommates'] = FieldValue.arrayRemove([displayName.trim()]);
    }

    await _groupDoc(groupId).update(updates);
  }

  Stream<List<GroupMember>> watchMembers(String groupId) {
    return _groupDoc(groupId).snapshots().map((snap) {
      final data = snap.data();
      if (data == null) return const <GroupMember>[];

      final rawNames = data['memberNames'];
      final members = <GroupMember>[];

      if (rawNames is Map) {
        for (final entry in rawNames.entries) {
          final memberUid = entry.key.toString().trim();
          final memberName = entry.value?.toString().trim() ?? '';
          if (memberUid.isNotEmpty) {
            members.add(GroupMember(uid: memberUid, name: memberName));
          }
        }
      }

      final legacyNames = data['roommates'] as List<dynamic>? ?? const [];
      for (final raw in legacyNames) {
        if (raw is! String) continue;
        final name = raw.trim();
        if (name.isEmpty) continue;
        final alreadyPresent = members.any(
          (m) => m.name.trim().toLowerCase() == name.toLowerCase(),
        );
        if (!alreadyPresent) {
          members.add(GroupMember(uid: 'legacy_$name', name: name));
        }
      }

      return members;
    });
  }

  Stream<RoomTasksMap> watchCleaningTasks(String groupId) {
    return _groupDoc(groupId).snapshots().map((snap) {
      final data = snap.data();
      final rawRooms = data?['cleaningTasks'];

      if (rawRooms is! Map) {
        return <String, List<CleaningTask>>{};
      }

      final result = <String, List<CleaningTask>>{};

      for (final roomEntry in rawRooms.entries) {
        final roomName = roomEntry.key?.toString() ?? '';
        final rawTasks = roomEntry.value;

        if (roomName.isEmpty || rawTasks is! List<dynamic>) continue;

        result[roomName] = [
          for (final item in rawTasks)
            if (item is Map<String, dynamic>)
              CleaningTask.fromJson(item)
            else if (item is Map)
              CleaningTask.fromJson(Map<String, dynamic>.from(item)),
        ];
      }

      return result;
    });
  }

  Future<bool> updateRoomAndShifts(
    String groupId,
    String oldRoomName, {
    String? newRoomName,
  }) async {
    if (groupId.isEmpty) return false;

    final renamed = newRoomName?.trim();

    if (renamed != null && renamed.isEmpty) return false;

    final doc = _groupDoc(groupId);

    return _db.runTransaction<bool>((transaction) async {
      final snapshot = await transaction.get(doc);
      final data = snapshot.data();
      final rawRooms = data?['cleaningTasks'];

      if (rawRooms is! Map || !rawRooms.containsKey(oldRoomName)) {
        return false;
      }

      final rooms = Map<String, dynamic>.from(rawRooms);

      if (renamed != null) {
        if (renamed == oldRoomName) return true;

        final alreadyExists = rooms.keys.any(
          (room) =>
              room != oldRoomName &&
              room.toLowerCase() == renamed.toLowerCase(),
        );

        if (alreadyExists) return false;
      }

      final updatedRooms = <String, dynamic>{
        for (final entry in rooms.entries)
          if (entry.key != oldRoomName)
            entry.key: entry.value
          else if (renamed != null)
            renamed: entry.value,
      };

      final updates = <String, dynamic>{
        'cleaningTasks': updatedRooms,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final field = data?.containsKey('calendarSchedule') == true
          ? 'calendarSchedule'
          : 'weeklySchedule';

      final rawSchedule = data?[field];
      final todayKey = ScheduleDates.key(DateTime.now());

      if (field == 'calendarSchedule' && rawSchedule is! Map) {
        throw StateError('Invalid calendar schedule.');
      }

      if (rawSchedule is Map) {
        final schedule = Map<String, dynamic>.from(rawSchedule);

        for (final entry in schedule.entries.toList()) {
          if (field == 'calendarSchedule') {
            if (ScheduleDates.fromKey(entry.key) == null ||
                entry.key.compareTo(todayKey) < 0) {
              continue;
            }
          }

          final shifts = entry.value;

          if (shifts is! List) continue;

          final updatedShifts = <dynamic>[];

          for (final shift in shifts) {
            if (shift is Map && shift['room'] == oldRoomName) {
              if (renamed != null) {
                updatedShifts.add({
                  ...(Map<String, dynamic>.from(shift)
                    ..remove('exchangeRevision')),
                  'room': renamed,
                });
              }
            } else {
              updatedShifts.add(shift);
            }
          }

          if (field == 'calendarSchedule' && updatedShifts.isEmpty) {
            schedule.remove(entry.key);
          } else {
            schedule[entry.key] = updatedShifts;
          }
        }

        updates[field] = schedule;
      }

      transaction.update(doc, updates);

      return true;
    });
  }

  Future<void> updateCleaningTasks(String groupId, RoomTasksMap rooms) async {
    final encoded = <String, dynamic>{
      for (final entry in rooms.entries)
        entry.key: entry.value.map((task) => task.toJson()).toList(),
    };

    await _groupDoc(groupId).update({
      'cleaningTasks': encoded,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<ShoppingItem>> watchShoppingList(String groupId) {
    return _groupDoc(groupId).snapshots().map((snap) {
      final data = snap.data();
      final rawItems = data?['shoppingList'];

      if (rawItems is! List<dynamic>) {
        return <ShoppingItem>[];
      }

      return [
        for (final item in rawItems)
          if (item is Map<String, dynamic>)
            ShoppingItem.fromJson(item)
          else if (item is Map)
            ShoppingItem.fromJson(Map<String, dynamic>.from(item)),
      ];
    });
  }

  Future<void> updateShoppingList(
    String groupId,
    List<ShoppingItem> items, {
    required List<ShoppingItem> expectedItems,
    ShoppingPurchase? newPurchase,
  }) async {
    final doc = _groupDoc(groupId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(doc);
      final data = snapshot.data();

      if (data == null) {
        throw StateError('Group not found.');
      }

      final rawItems = data['shoppingList'];

      if (rawItems is! List || rawItems.any((item) => item is! Map)) {
        throw StateError('Shopping list unavailable.');
      }

      final current = [
        for (final item in rawItems)
          ShoppingItem.fromJson(Map<String, dynamic>.from(item as Map)),
      ];

      if (current.length != expectedItems.length) {
        throw StateError('Shopping list changed. Please try again.');
      }

      for (var index = 0; index < current.length; index++) {
        if (jsonEncode(current[index].toJson()) !=
            jsonEncode(expectedItems[index].toJson())) {
          throw StateError('Shopping list changed. Please try again.');
        }
      }

      ShoppingItem? registeredItem;
      if (newPurchase != null) {
        final rawNames = data['memberNames'];
        final rawUids = data['memberUids'];

        final memberIds = <String>{
          if (rawNames is Map) ...rawNames.keys.whereType<String>(),
          if (rawUids is List) ...rawUids.whereType<String>(),
        };

        final purchaseIndex = items.indexWhere(
          (item) => identical(item.purchase, newPurchase),
        );

        if (purchaseIndex < 0 || purchaseIndex >= current.length) {
          throw StateError('Product not found.');
        }

        final previousPurchase = current[purchaseIndex].purchase;
        if (previousPurchase == null && !current[purchaseIndex].isBought) {
          registeredItem = items[purchaseIndex];
        }

        if (previousPurchase != null &&
            current[purchaseIndex].id == items[purchaseIndex].id) {
          memberIds.add(previousPurchase.paidBy.uid);
          memberIds.addAll(
            previousPurchase.splitBetween.map((member) => member.uid),
          );
        }

        if (!memberIds.contains(newPurchase.paidBy.uid) ||
            newPurchase.splitBetween.any(
              (member) => !memberIds.contains(member.uid),
            )) {
          throw StateError('Group members changed. Please try again.');
        }
      }

      final updated = [
        for (final item in items)
          if (item.id.isEmpty) item.copyWith(id: _groupsCol.doc().id) else item,
      ];

      transaction.update(doc, {
        'shoppingList': updated.map((item) => item.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (registeredItem != null) {
        HouseActivityService.record(
          transaction,
          doc,
          data,
          HouseActivityType.purchaseRegistered,
          registeredItem.name,
        );
      }
    });
  }

  List<ShoppingRepayment> _decodeShoppingRepayments(Object? raw) {
    if (raw == null) return [];

    if (raw is! List || raw.any((item) => item is! Map)) {
      throw StateError('Shopping repayments unavailable.');
    }

    return [
      for (final item in raw)
        ShoppingRepayment.fromJson(Map<String, dynamic>.from(item as Map)),
    ];
  }

  Stream<List<ShoppingRepayment>> watchShoppingRepayments(String groupId) {
    return _groupDoc(groupId).snapshots().map((snapshot) {
      final data = snapshot.data();

      if (data == null) {
        throw StateError('Group not found.');
      }

      return _decodeShoppingRepayments(data['shoppingRepayments']);
    });
  }

  Future<void> registerShoppingRepayment({
    required String groupId,
    required GroupMember fromMember,
    required GroupMember toMember,
    required int amountCents,
    required String recordedByUid,
  }) async {
    final doc = _groupDoc(groupId);

    final repayment = ShoppingRepayment(
      id: _groupsCol.doc().id,
      fromMember: fromMember,
      toMember: toMember,
      amountCents: amountCents,
      recordedAt: DateTime.now(),
      recordedByUid: recordedByUid,
    );

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(doc);
      final data = snapshot.data();

      if (data == null) {
        throw StateError('Group not found.');
      }

      final memberUids = data['memberUids'];

      if (memberUids is! List || !memberUids.contains(recordedByUid)) {
        throw StateError('You are no longer a group member.');
      }

      final rawItems = data['shoppingList'];

      if (rawItems is! List || rawItems.any((item) => item is! Map)) {
        throw StateError('Shopping list unavailable.');
      }

      final items = [
        for (final item in rawItems)
          ShoppingItem.fromJson(Map<String, dynamic>.from(item as Map)),
      ];

      final repayments = _decodeShoppingRepayments(data['shoppingRepayments']);

      final balances = ShoppingBalanceCalculator.calculate(
        items,
        repayments: repayments,
      );

      final debt = -(balances[fromMember.uid] ?? 0);
      final credit = balances[toMember.uid] ?? 0;

      if (amountCents > debt || amountCents > credit) {
        throw StateError(
          'Outstanding balances changed. Check them and try again.',
        );
      }

      transaction.update(doc, {
        'shoppingRepayments': [
          ...repayments.map((item) => item.toJson()),
          repayment.toJson(),
        ],
        'updatedAt': FieldValue.serverTimestamp(),
      });
      HouseActivityService.record(
        transaction,
        doc,
        data,
        HouseActivityType.repaymentRecorded,
        '${fromMember.displayName} → ${toMember.displayName}',
      );
    });
  }

  Future<void> ensureCalendarSchedule(String groupId) async {
    final doc = _groupDoc(groupId);
    final migrationDate = DateTime.now();

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(doc);
      final data = snapshot.data();

      if (data == null) {
        throw StateError('Group not found.');
      }

      if (data.containsKey('calendarSchedule')) {
        if (data['calendarSchedule'] is! Map) {
          throw StateError('Invalid calendar schedule.');
        }

        return;
      }

      final schedule = CalendarScheduleData.fromLegacy(
        data['weeklySchedule'],
        migrationDate,
      );

      transaction.update(doc, {
        'calendarSchedule': CalendarScheduleData.encode(schedule),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<DatedShiftsMap> watchCalendarSchedule(String groupId) async* {
    await ensureCalendarSchedule(groupId);

    yield* _groupDoc(groupId)
        .snapshots()
        .where(
          (snapshot) =>
              snapshot.exists && snapshot.data()?['calendarSchedule'] is Map,
        )
        .map(
          (snapshot) =>
              CalendarScheduleData.decode(snapshot.data()?['calendarSchedule']),
        );
  }

  Future<void> updateCalendarDay(
    String groupId,
    String dateKey,
    List<CleaningShift> shifts, {
    required List<CleaningShift> expectedShifts,
    int? completedShiftIndex,
  }) async {
    if (ScheduleDates.fromKey(dateKey) == null) {
      throw ArgumentError('Invalid calendar date.');
    }

    final doc = _groupDoc(groupId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(doc);
      final data = snapshot.data();
      final rawSchedule = data?['calendarSchedule'];

      if (data == null || rawSchedule is! Map) {
        throw StateError('Calendar not available.');
      }

      final schedule = CalendarScheduleData.decode(rawSchedule);
      final current = schedule[dateKey] ?? const <CleaningShift>[];

      if (current.length != expectedShifts.length) {
        throw StateError('Shifts changed. Please try again.');
      }

      for (var i = 0; i < current.length; i++) {
        final expected = expectedShifts[i].toJson();

        final actual = current[i].toJson();
        if (actual.length != expected.length ||
            actual.entries.any((entry) => expected[entry.key] != entry.value)) {
          throw StateError('Shifts changed. Please try again.');
        }
      }

      AbsenceShiftAdjustment.validateDayChange(
        previous: current,
        next: shifts,
        absent: _decodeAbsencesMap(data)[dateKey] ?? const <String>{},
        members: _calendarMembers(data),
      );

      final updatedSchedule = Map<String, dynamic>.from(rawSchedule);

      if (shifts.isEmpty) {
        updatedSchedule.remove(dateKey);
      } else {
        updatedSchedule[dateKey] = shifts
            .map((shift) => shift.toJson())
            .toList();
      }

      transaction.update(doc, {
        'calendarSchedule': updatedSchedule,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (completedShiftIndex != null &&
          completedShiftIndex >= 0 &&
          completedShiftIndex < current.length &&
          completedShiftIndex < shifts.length &&
          !current[completedShiftIndex].isCompleted &&
          shifts[completedShiftIndex].isCompleted) {
        HouseActivityService.record(
          transaction,
          doc,
          data,
          HouseActivityType.cleaningCompleted,
          '${shifts[completedShiftIndex].room} · $dateKey',
        );
      }
    });
  }

  Future<ShiftGenerationResult> applyGeneratedShifts(
    String groupId, {
    required DateTime selectedDate,
    required ShiftGenerationConfig config,
  }) async {
    if (groupId.isEmpty) throw ArgumentError('Invalid home group.');

    final doc = _groupDoc(groupId);
    final today = ScheduleDates.dateOnly(DateTime.now());

    // Generate inside the transaction so concurrent changes in rooms,
    // absences, members and calendar are included on every retry.
    return _db.runTransaction<ShiftGenerationResult>((transaction) async {
      final snapshot = await transaction.get(doc);
      final data = snapshot.data();
      if (data == null) throw StateError('Group not found.');

      final rawSchedule = data['calendarSchedule'];
      if (rawSchedule is! Map) {
        throw StateError('Calendar not available.');
      }

      final rawRooms = data['cleaningTasks'];
      if (rawRooms is! Map ||
          config.repetitionsByRoom.keys.any(
            (room) => !rawRooms.containsKey(room),
          )) {
        throw StateError('Rooms changed. Please reopen auto-generate.');
      }

      final rawNames = data['memberNames'];
      final rawUids = data['memberUids'];
      final names = <String, String>{
        if (rawNames is Map)
          for (final entry in rawNames.entries)
            entry.key.toString().trim(): entry.value?.toString() ?? '',
      };
      if (rawUids is List) {
        for (final uid in rawUids.whereType<String>()) {
          names.putIfAbsent(uid.trim(), () => uid);
        }
      }
      final members = [
        for (final entry in names.entries)
          GroupMember(uid: entry.key, name: entry.value),
      ];

      final decoded = CalendarScheduleData.decode(rawSchedule);
      final result = ShiftGenerator.generateAdditions(
        selectedDate: selectedDate,
        today: today,
        members: members,
        existingSchedule: decoded,
        absencesByDate: _decodeAbsencesMap(data),
        config: config,
      );

      if (result.addedCount == 0) return result;

      final updatedSchedule = Map<String, dynamic>.from(rawSchedule);
      for (final entry in result.additions.entries) {
        updatedSchedule[entry.key] = [
          ...(rawSchedule[entry.key] as List? ?? const []),
          for (final shift in entry.value) shift.toJson(),
        ];
      }

      transaction.update(doc, {
        'calendarSchedule': updatedSchedule,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return result;
    });
  }

  Map<String, Set<String>> _decodeAbsencesMap(Map<String, dynamic>? data) {
    final raw = data?['absences'];
    if (raw is! Map) {
      return <String, Set<String>>{};
    }

    final result = <String, Set<String>>{};
    for (final entry in raw.entries) {
      final dateKey = entry.key.toString().trim();
      if (ScheduleDates.fromKey(dateKey) == null) continue;

      final list = entry.value;
      if (list is! List) continue;

      final uids = <String>{};
      for (final uid in list) {
        if (uid is String && uid.trim().isNotEmpty) {
          uids.add(uid.trim());
        }
      }
      if (uids.isNotEmpty) {
        result[dateKey] = uids;
      }
    }
    return result;
  }

  Stream<Map<String, Set<String>>> watchAbsences(String groupId) {
    if (groupId.isEmpty) {
      return Stream.value(<String, Set<String>>{});
    }
    return _groupDoc(groupId)
        .snapshots()
        .map((snap) => _decodeAbsencesMap(snap.data()));
  }

  Future<Map<String, Set<String>>> fetchAbsencesOnce(String groupId) async {
    if (groupId.isEmpty) {
      return <String, Set<String>>{};
    }
    final snap = await _groupDoc(groupId).get();
    return _decodeAbsencesMap(snap.data());
  }

  Set<String> _registeredCalendarUids(Map<String, dynamic> data) {
    final rawUids = data['memberUids'];
    return {
      if (rawUids is List)
        for (final uid in rawUids.whereType<String>())
          if (uid.trim().isNotEmpty) uid.trim(),
    };
  }

  List<GroupMember> _calendarMembers(Map<String, dynamic> data) {
    final rawNames = data['memberNames'];
    final names = <String, String>{
      if (rawNames is Map)
        for (final entry in rawNames.entries)
          if (entry.key.toString().trim().isNotEmpty)
            entry.key.toString().trim(): entry.value?.toString() ?? '',
    };
    for (final uid in _registeredCalendarUids(data)) {
      names.putIfAbsent(uid, () => uid);
    }
    return [
      for (final entry in names.entries)
        GroupMember(uid: entry.key, name: entry.value),
    ];
  }

  /// Update only the assignment fields of modified rows, preserving all other
  /// calendar data and clearing exchange revisions on reassigned shifts.
  Map<String, dynamic>? _adjustCalendarForAbsences(
    Map<String, dynamic> data,
    Map<String, Set<String>> absences,
    Iterable<String> affectedDates,
    DateTime today, {
    bool fillUnassigned = false,
  }) {
    final raw = data['calendarSchedule'];
    if (raw is! Map) {
      throw StateError('Calendar not available.');
    }
    final schedule = CalendarScheduleData.decode(raw);
    final changes = AbsenceShiftAdjustment.adjust(
      schedule: schedule,
      affectedDates: affectedDates,
      today: today,
      members: _calendarMembers(data),
      registeredUids: _registeredCalendarUids(data),
      absences: absences,
      fillUnassigned: fillUnassigned,
    );
    if (changes.isEmpty) return null;

    final updated = Map<String, dynamic>.from(raw);
    for (final entry in changes.entries) {
      final original = raw[entry.key] as List;
      final previous = schedule[entry.key]!;
      if (original.length != previous.length ||
          previous.length != entry.value.length) {
        throw StateError('Calendar day contains invalid shifts.');
      }
      updated[entry.key] = [
        for (var index = 0; index < previous.length; index++)
          if (identical(previous[index], entry.value[index]))
            original[index]
          else
            (Map<String, dynamic>.from(original[index] as Map)
              ..['assignedTo'] = entry.value[index].assignedTo
              ..['assignedToUid'] = entry.value[index].assignedToUid
              ..remove('exchangeRevision')),
      ];
    }
    return updated;
  }

  Future<void> setAbsenceRange({
    required String groupId,
    required String uid,
    required List<String> dateKeys,
  }) async {
    if (groupId.isEmpty || uid.isEmpty || dateKeys.isEmpty) return;

    final doc = _groupDoc(groupId);
    final today = ScheduleDates.dateOnly(DateTime.now());
    await _db.runTransaction<void>((transaction) async {
      final snap = await transaction.get(doc);
      final data = snap.data();
      if (data == null) throw StateError('Group not found.');

      final updated = _decodeAbsencesMap(data);

      final affectedDates = dateKeys
          .where((key) => ScheduleDates.fromKey(key) != null)
          .toSet();
      if (affectedDates.isEmpty) return;

      final addedDates = <String>[];
      for (final key in affectedDates) {
        if (updated.putIfAbsent(key, () => <String>{}).add(uid)) {
          addedDates.add(key);
        }
      }
      addedDates.sort();

      final calendar = _adjustCalendarForAbsences(
        data,
        updated,
        affectedDates,
        today,
      );
      // Re-saving an existing period repairs stale assignments without
      // recording a duplicate absence in House activity.
      if (addedDates.isEmpty && calendar == null) return;

      final encoded = <String, List<String>>{};
      for (final entry in updated.entries) {
        if (entry.value.isNotEmpty) {
          final sorted = entry.value.toList()..sort();
          encoded[entry.key] = sorted;
        }
      }

      transaction.update(doc, {
        if (addedDates.isNotEmpty) 'absences': encoded,
        if (calendar != null) 'calendarSchedule': calendar,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (addedDates.isNotEmpty) {
        HouseActivityService.record(
          transaction,
          doc,
          data,
          HouseActivityType.absenceAdded,
          addedDates.length == 1
              ? addedDates.first
              : '${addedDates.length} days · ${addedDates.first} – ${addedDates.last}',
        );
      }
    });
  }

  Future<void> removeAbsenceDate({
    required String groupId,
    required String uid,
    required String dateKey,
  }) async {
    if (groupId.isEmpty || uid.isEmpty) return;

    final doc = _groupDoc(groupId);
    final today = ScheduleDates.dateOnly(DateTime.now());
    await _db.runTransaction<void>((transaction) async {
      final snap = await transaction.get(doc);
      final data = snap.data();
      if (data == null) throw StateError('Group not found.');

      final updated = _decodeAbsencesMap(data);
      final setForDay = updated[dateKey];
      if (setForDay == null || !setForDay.remove(uid)) return;
      if (setForDay.isEmpty) updated.remove(dateKey);

      final calendar = _adjustCalendarForAbsences(
        data,
        updated,
        [dateKey],
        today,
        fillUnassigned: true,
      );

      final encoded = <String, List<String>>{};
      for (final entry in updated.entries) {
        if (entry.value.isNotEmpty) {
          final sorted = entry.value.toList()..sort();
          encoded[entry.key] = sorted;
        }
      }

      transaction.update(doc, {
        'absences': encoded,
        if (calendar != null) 'calendarSchedule': calendar,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
