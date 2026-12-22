// GROUP MEMBER MODEL
class GroupMember {
  final String uid;
  final String name;

  // Live presentation metadata; not part of financial/history snapshots.
  final String? avatarCode;
  final bool isRegistered;

  const GroupMember({
    required this.uid,
    required this.name,
    this.avatarCode,
    this.isRegistered = true,
  });

  String get displayName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? 'Member ($uid)' : trimmed;
  }

  Map<String, dynamic> toJson() {
    return {'uid': uid, 'name': name};
  }

  factory GroupMember.fromJson(Map<String, dynamic> json) {
    return GroupMember(
      uid: json['uid'] as String? ?? '',
      name: json['name'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GroupMember &&
        other.uid == uid &&
        other.name == name &&
        other.avatarCode == avatarCode &&
        other.isRegistered == isRegistered;
  }

  @override
  int get hashCode => Object.hash(uid, name, avatarCode, isRegistered);
}
