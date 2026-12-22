import '../models/avatar_choice.dart';
import '../models/group_member.dart';

class GroupProfileData {
  GroupProfileData._();

  static Map<String, dynamic> profileUpdate(
    Map<String, dynamic> data, {
    required String uid,
    required String name,
    required String? avatarCode,
  }) {
    final uids = data['memberUids'];
    if (uids is! List || !uids.contains(uid)) return {};
    final names = Map<String, dynamic>.from(data['memberNames'] as Map? ?? {});
    final avatars = Map<String, dynamic>.from(
      data['memberAvatars'] as Map? ?? {},
    );
    final code = AvatarChoice.parse(avatarCode).code;
    final updatedName = name.trim();
    final previousName = names[uid]?.toString().trim() ?? '';
    final changes = <String, dynamic>{};
    if (avatars[uid] != code) {
      avatars[uid] = code;
      changes['memberAvatars'] = avatars;
    }
    if (updatedName.isNotEmpty && previousName != updatedName) {
      names[uid] = updatedName;
      changes['memberNames'] = names;

      // Preserve names of other registered or legacy roommates, including
      // roommates that happen to have the same display name.
      final oldRoommates = (data['roommates'] as List? ?? [])
          .whereType<String>();
      final stillUsed = names.values.any(
        (value) =>
            value.toString().trim().toLowerCase() == previousName.toLowerCase(),
      );
      final nextRoommates = <String>[
        for (final entry in oldRoommates)
          if (previousName.isEmpty ||
              stillUsed ||
              entry.trim().toLowerCase() != previousName.toLowerCase())
            entry,
      ];
      if (!nextRoommates.any(
        (entry) => entry.trim().toLowerCase() == updatedName.toLowerCase(),
      )) {
        nextRoommates.add(updatedName);
      }
      changes['roommates'] = nextRoommates;
    }
    return changes;
  }

  static List<GroupMember> members(Map<String, dynamic> data) {
    final rawNames = data['memberNames'];
    final rawAvatars = data['memberAvatars'];
    final rawUids = data['memberUids'];
    final names = <String, String>{
      if (rawNames is Map)
        for (final entry in rawNames.entries)
          if (entry.key.toString().trim().isNotEmpty)
            entry.key.toString().trim(): entry.value?.toString().trim() ?? '',
    };
    if (rawUids is List) {
      for (final uid in rawUids.whereType<String>()) {
        if (uid.trim().isNotEmpty) names.putIfAbsent(uid, () => uid);
      }
    }
    final result = [
      for (final entry in names.entries)
        GroupMember(
          uid: entry.key,
          name: entry.value,
          isRegistered: rawUids is List && rawUids.contains(entry.key),
          avatarCode: rawAvatars is Map && rawAvatars[entry.key] is String
              ? rawAvatars[entry.key] as String
              : null,
        ),
    ];
    for (final raw in (data['roommates'] as List? ?? []).whereType<String>()) {
      final name = raw.trim();
      if (name.isNotEmpty &&
          !result.any(
            (member) => member.name.trim().toLowerCase() == name.toLowerCase(),
          )) {
        result.add(
          GroupMember(uid: 'legacy_$name', name: name, isRegistered: false),
        );
      }
    }
    return result;
  }

  static String displayName(
    String uid,
    String fallback,
    Iterable<GroupMember> members,
  ) {
    if (uid.trim().isNotEmpty) {
      for (final member in members) {
        if (member.uid == uid && member.name.trim().isNotEmpty) {
          return member.displayName;
        }
      }
    }
    return fallback;
  }
}
