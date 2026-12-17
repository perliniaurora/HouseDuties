import 'group_member.dart';

class ShoppingPurchase {
  final int totalCents;
  final GroupMember paidBy;
  final List<GroupMember> splitBetween;
  final DateTime purchasedAt;

  ShoppingPurchase({
    required this.totalCents,
    required this.paidBy,
    required List<GroupMember> splitBetween,
    required DateTime purchasedAt,
  }) : splitBetween = List.unmodifiable(splitBetween),
       purchasedAt = purchasedAt.toUtc() {
    final participantIds = splitBetween.map((member) => member.uid).toSet();

    if (totalCents <= 0 ||
        paidBy.uid.trim().isEmpty ||
        splitBetween.isEmpty ||
        splitBetween.any((member) => member.uid.trim().isEmpty) ||
        participantIds.length != splitBetween.length) {
      throw ArgumentError('Invalid shopping purchase.');
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'totalCents': totalCents,
      'paidBy': paidBy.toJson(),
      'splitBetween': splitBetween.map((member) => member.toJson()).toList(),
      'purchasedAt': purchasedAt.toIso8601String(),
    };
  }

  static GroupMember? _readMember(Object? raw) {
    if (raw is! Map || raw['uid'] is! String || raw['name'] is! String) {
      return null;
    }

    final uid = raw['uid'] as String;

    if (uid.trim().isEmpty) return null;

    return GroupMember(uid: uid, name: raw['name'] as String);
  }

  static ShoppingPurchase? tryFromJson(Object? raw) {
    if (raw is! Map) return null;

    final total = raw['totalCents'];
    final payer = _readMember(raw['paidBy']);
    final participants = raw['splitBetween'];
    final rawDate = raw['purchasedAt'];

    if (total is! int ||
        total <= 0 ||
        payer == null ||
        participants is! List ||
        rawDate is! String) {
      return null;
    }

    final date = DateTime.tryParse(rawDate);

    if (date == null) return null;

    final members = <GroupMember>[];

    for (final participant in participants) {
      final member = _readMember(participant);

      if (member == null) return null;

      members.add(member);
    }

    if (members.isEmpty ||
        members.map((member) => member.uid).toSet().length != members.length) {
      return null;
    }

    return ShoppingPurchase(
      totalCents: total,
      paidBy: payer,
      splitBetween: members,
      purchasedAt: date,
    );
  }
}
