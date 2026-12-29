import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/house_activity.dart';


class HouseActivityService {
  HouseActivityService._();

  static void record(
  Transaction transaction,
  DocumentReference<Map<String, dynamic>> group,
  Map<String, dynamic> groupData,
  HouseActivityType type,
  String detail, {
  FirebaseAuth? auth,
  List<String> effectiveDates = const [],
}) {
  final uid = (auth ?? FirebaseAuth.instance).currentUser?.uid;
  if (uid == null || uid.isEmpty) {
    throw StateError('Sign in to record house activity.');
  }
  final names = groupData['memberNames'];
  final name = names is Map ? names[uid] : null;

  transaction.set(group.collection('houseActivity').doc(), {
    'actorUid': uid,
    'actorName': name is String ? name : '',
    'type': type.name,
    'detail': String.fromCharCodes(detail.trim().runes.take(300)),
    if (effectiveDates.isNotEmpty) 'effectiveDates': effectiveDates,
    'createdAt': FieldValue.serverTimestamp(),
  });
}

  static Stream<List<HouseActivity>> watch(
    DocumentReference<Map<String, dynamic>> group,
  ) {
    return group
        .collection('houseActivity')
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map((snapshot) {
          final activities = <HouseActivity>[];
          for (final doc in snapshot.docs) {
            final data = doc.data();
            final timestamp = data['createdAt'];
            final activity = HouseActivity.tryFromData(
              data,
              timestamp is Timestamp ? timestamp.toDate() : null,
            );
            if (activity != null) activities.add(activity);
          }
          return activities;
        });
  }
}
