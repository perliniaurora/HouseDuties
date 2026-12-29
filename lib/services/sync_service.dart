import 'dart:async';
import 'dart:isolate';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/calendar_schedule.dart';
import '../models/calendar_group_data.dart';
import '../models/cleaning_shift.dart';
import '../models/cleaning_task.dart';
import '../models/group_data.dart';
import '../models/group_member.dart';
import '../models/home_group.dart';
import '../models/house_activity.dart';
import '../models/shopping_item.dart';
import '../models/shopping_group_data.dart';
import '../models/shopping_purchase.dart';
import '../models/shopping_repayment.dart';
import '../utils/absence_shift_adjustment.dart';
import '../utils/cleaning_task_changes.dart';
import '../utils/cleaning_task_setup.dart';
import '../utils/shopping_list_changes.dart';
import '../utils/group_profile_data.dart';
import '../utils/schedule_dates.dart';
import '../utils/shift_generator.dart';
import '../utils/shopping_balance_calculator.dart';

import 'house_activity_service.dart';

typedef FirestoreDocMap = Map<String, dynamic>;
typedef FirestoreColRef = CollectionReference<FirestoreDocMap>;
typedef FirestoreDocRef = DocumentReference<FirestoreDocMap>;

class GroupSyncService {
  final FirebaseFirestore _db;
  final FirebaseAuth? _auth;

  GroupSyncService({FirebaseFirestore? db, this._auth})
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

      'cleaningTasks': <String, dynamic>{},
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
    final doc = _groupDoc(groupId);
    await _db.runTransaction<void>((transaction) async {
      final data = (await transaction.get(doc)).data();
      if (data == null) return;
      final avatars = Map<String, dynamic>.from(
        data['memberAvatars'] as Map? ?? {},
      );
      final hadAvatar = avatars.containsKey(uid);
      avatars.remove(uid);
      final names = Map<String, dynamic>.from(
        data['memberNames'] as Map? ?? {},
      );
      final removedName = names.remove(uid)?.toString() ?? displayName;
      final sameNameRemains = names.values.any(
        (value) =>
            value.toString().trim().toLowerCase() ==
            removedName.trim().toLowerCase(),
      );
      final remaining = _registeredCalendarUids(data)..remove(uid);
      final today = ScheduleDates.dateOnly(DateTime.now());
      final todayKey = ScheduleDates.key(today);
      final absences = _decodeAbsencesMap(data);
      var absencesChanged = false;
      for (final entry in absences.entries) {
        if (entry.key.compareTo(todayKey) >= 0 && entry.value.remove(uid)) {
          absencesChanged = true;
        }
      }
      final calendar = data['calendarSchedule'] is Map
          ? _adjustCalendarForAbsences(
              data,
              absences,
              CalendarScheduleData.decode(data['calendarSchedule']).keys,
              today,
              fillUnassigned: true,
              registeredUids: remaining,
            )
          : null;
      transaction.update(doc, {
        'memberUids': FieldValue.arrayRemove([uid]),
        'calendarSchedule': ?calendar,

        if (absencesChanged)
          'absences': {
            for (final entry in absences.entries)
              if (entry.value.isNotEmpty)
                entry.key: entry.value.toList()..sort(),
          },
        'memberNames': names,
        if (!sameNameRemains && removedName.trim().isNotEmpty)
          'roommates': FieldValue.arrayRemove([removedName.trim()]),
        if (hadAvatar) 'memberAvatars': avatars,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }


  Future<void> publishMemberProfile({
    required String uid,
    required String name,
    required String? avatarCode,
    required bool Function() sessionActive,
  }) async {
    if (!sessionActive()) return;
    final groups = await _groupsCol
        .where('memberUids', arrayContains: uid)
        .get(const GetOptions(source: Source.server));

    var failures = 0;
    for (final group in groups.docs) {
      if (!sessionActive()) return;
      try {
        await _db.runTransaction<void>((transaction) async {
          if (!sessionActive()) return;
          final snapshot = await transaction.get(group.reference);
          final data = snapshot.data();
          if (data == null || !sessionActive()) return;
          final changes = GroupProfileData.profileUpdate(
            data,
            uid: uid,
            name: name,
            avatarCode: avatarCode,
          );
          if (changes.isNotEmpty) {
            transaction.update(group.reference, {
              ...changes,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
        });
      } catch (_) {
        failures++;
      }
    }
    if (failures != 0 && sessionActive()) {
      throw StateError('Profile could not be shared with $failures group(s).');
    }
  }

  Stream<List<GroupMember>> watchMembers(String groupId) {
    return _groupDoc(groupId).snapshots().map((snap) {
      final data = snap.data();
      return data == null
          ? const <GroupMember>[]
          : GroupProfileData.members(data);
    });
  }

  Stream<RoomTasksMap> watchCleaningTasks(String groupId) {
    return _groupDoc(groupId).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (data == null) throw StateError('Group not found.');
      return CleaningTaskChanges.decodeRooms(data['cleaningTasks']);
    });
  }

  Future<int> importSuggestedCleaningTasks(String groupId) =>
      _applyCleaningTaskSetup(groupId, CleaningTaskSetup.importSuggested);

  Future<int> createCustomCleaningTask(
    String groupId, {
    required String roomName,
    required String taskName,
    required bool createRoom,
  }) => _applyCleaningTaskSetup(
    groupId,
    (raw) => CleaningTaskSetup.createCustom(
      raw,
      roomName: roomName,
      taskName: taskName,
      createRoom: createRoom,
    ),
  );

  Future<int> _applyCleaningTaskSetup(
    String groupId,
    CleaningTaskSetupResult Function(Object?) change,
  ) async {
    if (groupId.trim().isEmpty) throw ArgumentError('Invalid home group.');
    final doc = _groupDoc(groupId);
    return _db.runTransaction<int>((transaction) async {
      final data = (await transaction.get(doc)).data();
      if (data == null) throw StateError('Group not found.');

      final result = change(data['cleaningTasks']);
      if (result.addedCount > 0) {
        transaction.update(doc, {
          'cleaningTasks': result.rooms,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      return result.addedCount;
    });
  }

  Future<bool> createCleaningRoom(String groupId, String name) async {
    final roomName = name.trim();
    if (roomName.isEmpty || groupId.isEmpty) return false;
    final doc = _groupDoc(groupId);
    return _db.runTransaction<bool>((transaction) async {
      final data = (await transaction.get(doc)).data();
      final raw = data?['cleaningTasks'];
      final rooms = CleaningTaskChanges.decodeRooms(raw);
      if (rooms.keys.any(
        (key) => key.toLowerCase() == roomName.toLowerCase(),
      )) {
        return false;
      }
      transaction.update(doc, {
        'cleaningTasks': {
          ...Map<String, dynamic>.from(raw as Map),
          roomName: [],
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }

  Future<void> updateCleaningRoomTasks(
    String groupId,
    String roomName, {
    required List<CleaningTask> expected,
    required List<CleaningTask> proposed,
    bool append = false,
  }) async {
    final doc = _groupDoc(groupId);
    await _db.runTransaction<void>((transaction) async {
      final data = (await transaction.get(doc)).data();
      final raw = data?['cleaningTasks'];
      final rooms = CleaningTaskChanges.decodeRooms(raw);
      final updated = CleaningTaskChanges.apply(
        current: rooms[roomName],
        expected: expected,
        proposed: proposed,
        append: append,
      );

      transaction.update(doc, {
        'cleaningTasks': {
          ...Map<String, dynamic>.from(raw as Map),
          roomName: updated.map((task) => task.toJson()).toList(),
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<bool> updateRoomAndShifts(
    String groupId,
    String oldRoomName, {
    String? newRoomName,
    required List<CleaningTask> expectedTasks,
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

      final currentTasks = CleaningTaskChanges.decodeList(
        rawRooms[oldRoomName],
      );
      if (!CleaningTaskChanges.equal(currentTasks, expectedTasks)) {
        throw StateError('Room tasks changed. Please try again.');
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
          else
            ?renamed: entry.value,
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
            if (shift is Map &&
                shift['room'] == oldRoomName &&
                (field != 'calendarSchedule' || shift['isCompleted'] != true)) {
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

  Stream<ShoppingGroupData> watchShoppingData(String groupId) {
    return _groupDoc(groupId).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (data == null) throw StateError('Group not found.');
      return ShoppingGroupData.fromGroup(data);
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

      final current = ShoppingGroupData.decodeItems(data['shoppingList']);
      final change = ShoppingListChanges.apply(
        current: current,
        expected: expectedItems,
        proposed: items,
      );
      if (!change.changed) return;

      ShoppingItem? registeredItem;
      if (newPurchase != null) {
        final rawUids = data['memberUids'];
        final memberIds = <String>{
          if (rawUids is List) ...rawUids.whereType<String>(),
        };

        final previous = change.previous;
        final replacement = change.replacement;
        if (previous == null ||
            replacement == null ||
            !identical(replacement.purchase, newPurchase)) {
          throw StateError('Product not found.');
        }

        final previousPurchase = previous.purchase;
        if (previousPurchase == null && !previous.isBought) {
          registeredItem = replacement;
        }
        if (previousPurchase != null) {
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

      final rawItems = data['shoppingList'] as List;
      final original = Map<ShoppingItem, Map<String, dynamic>>.identity();
      for (var i = 0; i < current.length; i++) {
        original[current[i]] = Map<String, dynamic>.from(rawItems[i] as Map);
      }
      final updated = [
        for (final item in change.items)
          {
            ...(original[item] ?? item.toJson()),
            'id': item.id.isEmpty ? _groupsCol.doc().id : item.id,
          },
      ];

      transaction.update(doc, {
        'shoppingList': updated,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (registeredItem != null) {
        HouseActivityService.record(
          transaction,
          doc,
          data,
          HouseActivityType.purchaseRegistered,
          registeredItem.name,
          auth: _auth,
          
        );
      }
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

      final shopping = ShoppingGroupData.fromGroup(data);
      final items = shopping.items;
      final repayments = shopping.repayments;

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
          ...(data['shoppingRepayments'] as List? ?? const []),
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
        auth: _auth,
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

  Stream<CalendarGroupData> watchCalendarGroup(String groupId) async* {
    await ensureCalendarSchedule(groupId);

    yield* _groupDoc(groupId)
        .snapshots(includeMetadataChanges: true)
        .where(
          (snapshot) =>
              snapshot.exists && snapshot.data()?['calendarSchedule'] is Map,
        )
        .asyncMap((snapshot) async {
          final data = snapshot.data()!;

          if (snapshot.metadata.isFromCache ||
              snapshot.metadata.hasPendingWrites) {
            return _calendarGroupData(data);
          }
          final today = ScheduleDates.dateOnly(DateTime.now());
          final absences = _decodeAbsencesMap(data);
          final repair = _adjustCalendarForAbsences(
            data,
            absences,
            CalendarScheduleData.decode(data['calendarSchedule']).keys,
            today,
            fillUnassigned: true,
          );
          if (repair == null) {
            return _calendarGroupData(data);
          }


          return _db.runTransaction<CalendarGroupData>((transaction) async {
            final current = (await transaction.get(_groupDoc(groupId))).data();
            if (current == null) throw StateError('Group not found.');
            final currentAbsences = _decodeAbsencesMap(current);
            final updated = _adjustCalendarForAbsences(
              current,
              currentAbsences,
              CalendarScheduleData.decode(current['calendarSchedule']).keys,
              today,
              fillUnassigned: true,
            );
            if (updated != null) {
              transaction.update(_groupDoc(groupId), {
                'calendarSchedule': updated,
                'updatedAt': FieldValue.serverTimestamp(),
              });
            }
            return _calendarGroupData(current, repairedCalendar: updated);
          });
        });
  }

  CalendarGroupData _calendarGroupData(
    Map<String, dynamic> data, {
    Map<String, dynamic>? repairedCalendar,
  }) {
    return CalendarGroupData(
      shifts: CalendarScheduleData.decode(
        repairedCalendar ?? data['calendarSchedule'],
      ),
      members: _calendarMembers(data),
      absences: _decodeAbsencesMap(data),
    );
  }


  Stream<DatedShiftsMap> watchCalendarSchedule(String groupId) =>
      watchCalendarGroup(groupId).map((snapshot) => snapshot.shifts);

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

      if (completedShiftIndex != null &&
          completedShiftIndex >= 0 &&
          completedShiftIndex < shifts.length &&
          shifts[completedShiftIndex].isUnassigned) {
        throw StateError('Assign a roommate before completing this shift.');
      }

      AbsenceShiftAdjustment.validateDayChange(
        previous: current,
        next: shifts,
        absent: _decodeAbsencesMap(data)[dateKey] ?? const <String>{},
        members: _calendarMembers(data),
        registeredUids: _registeredCalendarUids(data),
      );

      CleaningTaskChanges.validateShiftRooms(
        rooms: CleaningTaskChanges.decodeRooms(data['cleaningTasks']).keys
            .toSet(),
        previous: current,
        next: shifts,
      );

      transaction.update(doc, {
        'calendarSchedule.$dateKey': shifts.isEmpty
            ? FieldValue.delete()
            : shifts.map((shift) => shift.toJson()).toList(),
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
          auth: _auth,
        );
      }
    });
  }

  Future<ShiftGenerationResult> applyGeneratedShifts(
    String groupId, {
    required DateTime selectedDate,
    required ShiftGenerationConfig config,
    Set<String>? excludedDates,
  }) async {
    if (groupId.isEmpty) throw ArgumentError('Invalid home group.');
    if (config.avoidItalianHolidays && excludedDates == null) {
      throw StateError('Holiday dates must be loaded before generation.');
    }

    final doc = _groupDoc(groupId);
    final today = ScheduleDates.dateOnly(DateTime.now());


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

      final members = _calendarMembers(data);
      final absences = _decodeAbsencesMap(data);
      final repaired = _adjustCalendarForAbsences(
        data,
        absences,
        CalendarScheduleData.decode(rawSchedule).keys,
        today,
        fillUnassigned: true,
      );
      final baseSchedule = repaired ?? rawSchedule;
      final decoded = CalendarScheduleData.decode(baseSchedule);

      final result = await _runShiftGeneration(
        selectedDate: selectedDate,
        today: today,
        members: members,
        existingSchedule: decoded,
        absencesByDate: absences,
        config: config,
        excludedDates: excludedDates,
      );

      if (result.addedCount == 0 && repaired == null) return result;

      final updatedSchedule = Map<String, dynamic>.from(baseSchedule);
      for (final entry in result.additions.entries) {
        updatedSchedule[entry.key] = [
          ...(baseSchedule[entry.key] as List? ?? const []),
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

  List<GroupMember> _calendarMembers(Map<String, dynamic> data) =>
      GroupProfileData.members(data);


  Map<String, dynamic>? _adjustCalendarForAbsences(
    Map<String, dynamic> data,
    Map<String, Set<String>> absences,
    Iterable<String> affectedDates,
    DateTime today, {
    bool fillUnassigned = false,
    Set<String>? registeredUids,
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
      registeredUids: registeredUids ?? _registeredCalendarUids(data),
      absences: absences,
      fillUnassigned: fillUnassigned,
      repairInvalidOwners: true,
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
      if (!_registeredCalendarUids(data).contains(uid)) {
        throw StateError('Select a registered group member.');
      }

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
        'calendarSchedule': ?calendar,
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
          auth: _auth,
          effectiveDates: addedDates,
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
      if (!_registeredCalendarUids(data).contains(uid)) {
        throw StateError('Select a registered group member.');
      }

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
        'calendarSchedule': ?calendar,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}

ShiftGenerationResult _generateShiftAdditions({
  required DateTime selectedDate,
  required DateTime today,
  required List<GroupMember> members,
  required Map<String, List<CleaningShift>> existingSchedule,
  required Map<String, Set<String>> absencesByDate,
  required ShiftGenerationConfig config,
  Set<String>? excludedDates,
}) {
  return ShiftGenerator.generateAdditions(
    selectedDate: selectedDate,
    today: today,
    members: members,
    existingSchedule: existingSchedule,
    absencesByDate: absencesByDate,
    config: config,
    excludedDates: excludedDates,
  );
}

Future<ShiftGenerationResult> _runShiftGeneration({
  required DateTime selectedDate,
  required DateTime today,
  required List<GroupMember> members,
  required Map<String, List<CleaningShift>> existingSchedule,
  required Map<String, Set<String>> absencesByDate,
  required ShiftGenerationConfig config,
  Set<String>? excludedDates,
}) {
  return Isolate.run<ShiftGenerationResult>(
    () => _generateShiftAdditions(
      selectedDate: selectedDate,
      today: today,
      members: members,
      existingSchedule: existingSchedule,
      absencesByDate: absencesByDate,
      config: config,
      excludedDates: excludedDates,
    ),
  );
}
