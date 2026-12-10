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

  // --- GRUPPI E COINQUILINI ---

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
    final initialRoommates = <String>[
      if (creatorDisplayName != null &&
          creatorDisplayName.trim().isNotEmpty)
        creatorDisplayName.trim(),
    ];

    await docRef.set({
      'name': name.trim(),
      'location': location.trim(),
      'ownerId': uid,
      'memberUids': [uid],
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

/*
  Future<bool> joinGroupById({
    required String groupId,
    required String uid,
    String? displayName,
  }) async {
    final trimmedId = groupId.trim();
    if (trimmedId.isEmpty) return false;

    final docRef = _groupDoc(trimmedId);
    final snap = await docRef.get();
    if (!snap.exists) return false;

    final updates = <String, dynamic>{
      'memberUids': FieldValue.arrayUnion([uid]),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (displayName != null && displayName.trim().isNotEmpty) {
      updates['roommates'] = FieldValue.arrayUnion([displayName.trim()]);
    }

    await docRef.update(updates);
    return true;
  }*/

  Future<bool> joinGroupById({
    required String groupId,
    required String uid,
    String? displayName,
  }) async {
    final trimmedId = groupId.trim();
    if (trimmedId.isEmpty) return false;

    try {
      final docRef = _groupDoc(trimmedId);
      final snap = await docRef.get();
      if (!snap.exists) return false;

      final updates = <String, dynamic>{
        'memberUids': FieldValue.arrayUnion([uid]),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (displayName != null && displayName.trim().isNotEmpty) {
        updates['roommates'] = FieldValue.arrayUnion([displayName.trim()]);
      }

      await docRef.update(updates);
      return true;
    } catch (_) {
      return false;
    }
  }
  

  Stream<List<String>> watchRoommates(String groupId) {
    return _groupDoc(groupId).snapshots().map((snap) {
      final data = snap.data();
      if (data == null) return const <String>[];
      final list = data['roommates'] as List<dynamic>? ?? const [];
      return list.whereType<String>().toList();
    });
  }

  Future<void> updateRoommates(
    String groupId,
    List<String> roommates,
  ) async {
    await _groupDoc(groupId).update({
      'roommates': roommates,
      'updatedAt': FieldValue.serverTimestamp(),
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
            ShoppingItem.fromJson(Map<String, dynamic>.from(item)),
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