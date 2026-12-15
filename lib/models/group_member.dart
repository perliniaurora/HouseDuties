// GROUP MEMBER MODEL
class GroupMember {
  final String uid;
  final String name;

  const GroupMember({
    required this.uid,
    required this.name,
  });

  String get displayName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? 'Member ($uid)' : trimmed;
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'name': name,
    };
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
        other.name == name;
  }

  @override
  int get hashCode => Object.hash(uid, name);
}
