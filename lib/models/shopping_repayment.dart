import 'group_member.dart';

class ShoppingRepayment {
  final String id;
  final GroupMember fromMember;
  final GroupMember toMember;
  final int amountCents;
  final DateTime recordedAt;
  final String recordedByUid;

  ShoppingRepayment({
    required this.id,
    required this.fromMember,
    required this.toMember,
    required this.amountCents,
    required DateTime recordedAt,
    required this.recordedByUid,
  }) : recordedAt = recordedAt.toUtc() {
    if (id.trim().isEmpty ||
        fromMember.uid.trim().isEmpty ||
        toMember.uid.trim().isEmpty ||
        fromMember.uid == toMember.uid ||
        amountCents <= 0 ||
        (recordedByUid != fromMember.uid && recordedByUid != toMember.uid)) {
      throw ArgumentError('Invalid shopping repayment.');
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'from': fromMember.toJson(),
      'to': toMember.toJson(),
      'amountCents': amountCents,
      'recordedAt': recordedAt.toIso8601String(),
      'recordedByUid': recordedByUid,
    };
  }

  factory ShoppingRepayment.fromJson(Map<String, dynamic> json) {
    return ShoppingRepayment(
      id: json['id'] as String,
      fromMember: GroupMember.fromJson(
        Map<String, dynamic>.from(json['from'] as Map),
      ),
      toMember: GroupMember.fromJson(
        Map<String, dynamic>.from(json['to'] as Map),
      ),
      amountCents: json['amountCents'] as int,
      recordedAt: DateTime.parse(json['recordedAt'] as String),
      recordedByUid: json['recordedByUid'] as String,
    );
  }
}
