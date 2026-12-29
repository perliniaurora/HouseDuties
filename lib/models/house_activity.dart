enum HouseActivityType {
  cleaningCompleted('completed a cleaning shift', 'calendarSchedule'),
  purchaseRegistered('registered a purchase', 'shoppingList'),
  repaymentRecorded('recorded a repayment', 'shoppingRepayments'),
  absenceAdded('added an absence', 'absences');

  final String description;
  final String groupField;

  const HouseActivityType(this.description, this.groupField);
}


class HouseActivity {
  final String actorUid;
  final String actorName;
  final HouseActivityType type;
  final String detail;
  final DateTime createdAt;
  final List<String> effectiveDates;

  const HouseActivity({
    required this.actorUid,
    required this.actorName,
    required this.type,
    required this.detail,
    required this.createdAt,
    this.effectiveDates = const [],
  });

  String get title =>
      '${actorName.trim().isEmpty ? 'A housemate' : actorName.trim()} '
      '${type.description}';

  static HouseActivity? tryFromData(
    Map<String, dynamic> data,
    DateTime? createdAt,
  ) {
    final uid = data['actorUid'];
    final name = data['actorName'];
    final detail = data['detail'];
    if (createdAt == null ||
        uid is! String ||
        uid.isEmpty ||
        name is! String ||
        detail is! String) {
      return null;
    }
    for (final type in HouseActivityType.values) {
      if (type.name == data['type']) {
  final rawDates = data['effectiveDates'];
  final effectiveDates = rawDates is List
      ? rawDates.whereType<String>().toList()
      : <String>[];

  return HouseActivity(
    actorUid: uid,
    actorName: name,
    type: type,
    detail: detail,
    createdAt: createdAt,
    effectiveDates: effectiveDates,
  );
}
    }
    return null;
  }
}
