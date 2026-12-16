class GroupInviteCode {
  GroupInviteCode._();

  static const String _prefix = 'houseduties:group:';

  static String encode(String groupId) => '$_prefix$groupId';

  static String? decode(String? value) {
    if (value == null || !value.startsWith(_prefix)) {
      return null;
    }

    final groupId = value.substring(_prefix.length);

    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(groupId)) {
      return null;
    }

    return groupId;
  }
}
