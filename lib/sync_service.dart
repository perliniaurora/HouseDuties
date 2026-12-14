/*
import 'package:cloud_firestore/cloud_firestore.dart';

import 'providers.dart';

typedef FirestoreDocMap = Map<String, dynamic>;
typedef FirestoreColRef = CollectionReference<FirestoreDocMap>;
typedef FirestoreDocRef = DocumentReference<FirestoreDocMap>;

class GroupSyncService {
  final FirebaseFirestore _db;

  GroupSyncService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  FirestoreColRef get _groupsCol => _db.collection('groups');

  FirestoreDocRef _groupDoc(String groupId) => _groupsCol.doc(groupId);

  // --- GRUPPI E MEMBRI ---

  Stream<List<HomeGroup>> watchGroupsForUser(String uid) {
    return _groupsCol
        .where('memberUids', arrayContains: uid)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return HomeGroup(
          id: doc.id,
          name: data['name'] as String? ?? '',
          location: data['location'] as String? ?? '',
        );
      }).toList();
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

    final initialRoommates = <String>[
      if (cleanName.isNotEmpty) cleanName,
    ];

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
          entry.key: entry.value.map((t) => t.toJson()).toList(),
      },
      'shoppingList':
          initialShoppingItems().map((i) => i.toJson()).toList(),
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

  // Join a group without reading its private data first.
  // Firestore Security Rules validate the membership update.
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

  // --- PULIZIE (CLEANING TASKS) ---

  Stream<RoomTasksMap> watchCleaningTasks(String groupId) {
    return _groupDoc(groupId).snapshots().map((snap) {
      final data = snap.data();
      final rawRooms = data?['cleaningTasks'];

      if (rawRooms is! Map<String, dynamic>) {
        return initialCleaningTasks();
      }

      final result = <String, List<CleaningTask>>{};

      for (final roomEntry in rawRooms.entries) {
        final rawTasks = roomEntry.value;

        if (rawTasks is! List<dynamic>) continue;

        result[roomEntry.key] = [
          for (final item in rawTasks)
            if (item is Map<String, dynamic>)
              CleaningTask.fromJson(item)
            else if (item is Map)
              CleaningTask.fromJson(
                Map<String, dynamic>.from(item),
              ),
        ];
      }

      return result;
    });
  }

  Future<void> updateCleaningTasks(
    String groupId,
    RoomTasksMap rooms,
  ) async {
    final encoded = <String, dynamic>{
      for (final entry in rooms.entries)
        entry.key: entry.value.map((task) => task.toJson()).toList(),
    };

    await _groupDoc(groupId).update({
      'cleaningTasks': encoded,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // --- LISTA DELLA SPESA (SHOPPING LIST) ---

  Stream<List<ShoppingItem>> watchShoppingList(String groupId) {
    return _groupDoc(groupId).snapshots().map((snap) {
      final data = snap.data();
      final rawItems = data?['shoppingList'];

      if (rawItems is! List<dynamic>) {
        return initialShoppingItems();
      }

      return [
        for (final item in rawItems)
          if (item is Map<String, dynamic>)
            ShoppingItem.fromJson(item)
          else if (item is Map)
            ShoppingItem.fromJson(
              Map<String, dynamic>.from(item),
            ),
      ];
    });
  }

  Future<void> updateShoppingList(
    String groupId,
    List<ShoppingItem> items,
  ) async {
    await _groupDoc(groupId).update({
      'shoppingList': items.map((item) => item.toJson()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // --- TURNI SETTIMANALI (WEEKLY SCHEDULE) ---

  Stream<WeeklyShiftsMap> watchWeeklySchedule(String groupId) {
    return _groupDoc(groupId).snapshots().map((snap) {
      final data = snap.data();
      final rawDays = data?['weeklySchedule'];

      if (rawDays is! Map<String, dynamic>) {
        return initialWeeklySchedule();
      }

      final schedule = initialWeeklySchedule();

      for (final dayEntry in rawDays.entries) {
        if (!schedule.containsKey(dayEntry.key)) continue;

        final rawShifts = dayEntry.value;

        if (rawShifts is! List<dynamic>) continue;

        schedule[dayEntry.key] = [
          for (final shift in rawShifts)
            if (shift is Map<String, dynamic>)
              CleaningShift.fromJson(shift)
            else if (shift is Map)
              CleaningShift.fromJson(
                Map<String, dynamic>.from(shift),
              ),
        ];
      }

      return schedule;
    });
  }

  Future<void> updateWeeklySchedule(
    String groupId,
    WeeklyShiftsMap schedule,
  ) async {
    final encoded = <String, dynamic>{
      for (final entry in schedule.entries)
        entry.key: entry.value.map((shift) => shift.toJson()).toList(),
    };

    await _groupDoc(groupId).update({
      'weeklySchedule': encoded,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
*/


import 'package:cloud_firestore/cloud_firestore.dart';

import 'providers.dart';

typedef FirestoreDocMap = Map<String, dynamic>;
typedef FirestoreColRef = CollectionReference<FirestoreDocMap>;
typedef FirestoreDocRef = DocumentReference<FirestoreDocMap>;

class GroupSyncService {
  final FirebaseFirestore _db;

  GroupSyncService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  FirestoreColRef get _groupsCol => _db.collection('groups');

  FirestoreDocRef _groupDoc(String groupId) => _groupsCol.doc(groupId);

  // --- GRUPPI E MEMBRI ---

  Stream<List<HomeGroup>> watchGroupsForUser(String uid) {
    final knownGroupIds = <String>{};

    return _groupsCol
        .where('memberUids', arrayContains: uid)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
      final groups = snapshot.docs
          .where((doc) =>
              !doc.metadata.hasPendingWrites ||
              knownGroupIds.contains(doc.id))
          .map((doc) {
        final data = doc.data();
        return HomeGroup(
          id: doc.id,
          name: data['name'] as String? ?? '',
          location: data['location'] as String? ?? '',
        );
      }).toList();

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

    final initialRoommates = <String>[
      if (cleanName.isNotEmpty) cleanName,
    ];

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

  // Join a group without reading its private data first.
  // Firestore Security Rules validate the membership update.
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

  // --- PULIZIE (CLEANING TASKS) ---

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
              CleaningTask.fromJson(
                Map<String, dynamic>.from(item),
              ),
        ];
      }

      return result;
    });
  }

  Future<void> updateCleaningTasks(
    String groupId,
    RoomTasksMap rooms,
  ) async {
    final encoded = <String, dynamic>{
      for (final entry in rooms.entries)
        entry.key: entry.value.map((task) => task.toJson()).toList(),
    };

    await _groupDoc(groupId).update({
      'cleaningTasks': encoded,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // --- LISTA DELLA SPESA (SHOPPING LIST) ---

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
            ShoppingItem.fromJson(
              Map<String, dynamic>.from(item),
            ),
      ];
    });
  }

  Future<void> updateShoppingList(
    String groupId,
    List<ShoppingItem> items,
  ) async {
    await _groupDoc(groupId).update({
      'shoppingList': items.map((item) => item.toJson()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // --- TURNI SETTIMANALI (WEEKLY SCHEDULE) ---

  Stream<WeeklyShiftsMap> watchWeeklySchedule(String groupId) {
    return _groupDoc(groupId).snapshots().map((snap) {
      final data = snap.data();
      final rawDays = data?['weeklySchedule'];

      if (rawDays is! Map) {
        return initialWeeklySchedule();
      }

      final schedule = initialWeeklySchedule();

      for (final dayEntry in rawDays.entries) {
        final dayKey = dayEntry.key?.toString() ?? '';
        if (!schedule.containsKey(dayKey)) continue;

        final rawShifts = dayEntry.value;

        if (rawShifts is! List<dynamic>) continue;

        schedule[dayKey] = [
          for (final shift in rawShifts)
            if (shift is Map<String, dynamic>)
              CleaningShift.fromJson(shift)
            else if (shift is Map)
              CleaningShift.fromJson(
                Map<String, dynamic>.from(shift),
              ),
        ];
      }

      return schedule;
    });
  }

  Future<void> updateWeeklySchedule(
    String groupId,
    WeeklyShiftsMap schedule,
  ) async {
    final encoded = <String, dynamic>{
      for (final entry in schedule.entries)
        entry.key: entry.value.map((shift) => shift.toJson()).toList(),
    };

    await _groupDoc(groupId).update({
      'weeklySchedule': encoded,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}