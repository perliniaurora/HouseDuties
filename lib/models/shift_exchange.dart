import 'cleaning_shift.dart';

/// The date, position and exact revision of a shift selected for exchange.
class ExchangeSlot {
  final String day;
  final int index;
  final CleaningShift shift;

  const ExchangeSlot({
    required this.day,
    required this.index,
    required this.shift,
  });

  String get label =>
      shift.task.isEmpty ? shift.room : '${shift.room} – ${shift.task}';

  Map<String, dynamic> toJson() => {
    'day': day,
    'index': index,
    'shift': shift.toJson(),
  };

  factory ExchangeSlot.fromJson(Map<String, dynamic> json) => ExchangeSlot(
    day: json['day'] as String,
    index: json['index'] as int,
    shift: CleaningShift.fromJson(
      Map<String, dynamic>.from(json['shift'] as Map),
    ),
  );
}

class ShiftExchange {
  final String id;
  final String requesterUid;
  final String recipientUid;
  final ExchangeSlot offered;
  final ExchangeSlot requested;
  final String status;

  const ShiftExchange({
    required this.id,
    required this.requesterUid,
    required this.recipientUid,
    required this.offered,
    required this.requested,
    this.status = 'pending',
  });

  Map<String, dynamic> toJson() => {
    'requesterUid': requesterUid,
    'recipientUid': recipientUid,
    'offered': offered.toJson(),
    'requested': requested.toJson(),
    'status': status,
  };

  factory ShiftExchange.fromJson(String id, Map<String, dynamic> json) =>
      ShiftExchange(
        id: id,
        requesterUid: json['requesterUid'] as String,
        recipientUid: json['recipientUid'] as String,
        offered: ExchangeSlot.fromJson(
          Map<String, dynamic>.from(json['offered'] as Map),
        ),
        requested: ExchangeSlot.fromJson(
          Map<String, dynamic>.from(json['requested'] as Map),
        ),
        status: json['status'] as String,
      );
}
