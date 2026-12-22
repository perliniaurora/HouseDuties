import '../models/calendar_schedule.dart';
import '../models/cleaning_shift.dart';
import '../models/shift_exchange.dart';
import 'schedule_dates.dart';

class ShiftExchangeException implements Exception {
  final String message;
  const ShiftExchangeException(this.message);
  @override
  String toString() => message;
}

enum ExchangeStatus {
  pending,
  accepted,
  declined,
  invalidated,
  expired,
  checking;

  String get label => switch (this) {
    ExchangeStatus.pending => 'Pending',
    ExchangeStatus.accepted => 'Accepted',
    ExchangeStatus.declined => 'Declined',
    ExchangeStatus.invalidated => 'No longer valid',
    ExchangeStatus.expired => 'Expired',
    ExchangeStatus.checking => 'Checking availability',
  };
}

class ExchangeScheduleState {
  final DatedShiftsMap schedule;
  final Set<String> memberUids;
  final Map<String, Set<String>> absences;

  const ExchangeScheduleState({
    required this.schedule,
    required this.memberUids,
    required this.absences,
  });
}

class ShiftExchangeLogic {
  ShiftExchangeLogic._();

  static bool sameShift(CleaningShift a, CleaningShift b) {
    final first = a.toJson();
    final second = b.toJson();
    return first.length == second.length &&
        first.entries.every((e) => second[e.key] == e.value);
  }

  static bool isFuture(String day, DateTime today) =>
      ScheduleDates.fromKey(day) != null &&
      day.compareTo(ScheduleDates.key(today)) > 0;

  static bool canOffer(ExchangeSlot slot, String uid, DateTime today) =>
      uid.isNotEmpty &&
      slot.shift.assignedToUid == uid &&
      !slot.shift.isCompleted &&
      isFuture(slot.day, today);

  /// Both recipients must be available on their new dates.
  static bool available(
    ExchangeSlot offered,
    ExchangeSlot requested,
    Map<String, Set<String>> absences,
  ) =>
      !(absences[offered.day] ?? const <String>{}).contains(
        requested.shift.assignedToUid,
      ) &&
      !(absences[requested.day] ?? const <String>{}).contains(
        offered.shift.assignedToUid,
      ) &&
      !(absences[offered.day] ?? const <String>{}).contains(
        offered.shift.assignedToUid,
      ) &&
      !(absences[requested.day] ?? const <String>{}).contains(
        requested.shift.assignedToUid,
      );

  static void validatePair({
    required ExchangeSlot offered,
    required ExchangeSlot requested,
    required String requesterUid,
    required Set<String> memberUids,
    required Map<String, Set<String>> absences,
    required DateTime today,
  }) {
    final otherUid = requested.shift.assignedToUid;
    if (!memberUids.contains(requesterUid) ||
        !memberUids.contains(otherUid) ||
        otherUid == requesterUid ||
        !canOffer(offered, requesterUid, today) ||
        !canOffer(requested, otherUid, today)) {
      throw const ShiftExchangeException(
        'Both shifts must be future, incomplete and assigned to different group members.',
      );
    }
    if (!available(offered, requested, absences)) {
      throw const ShiftExchangeException(
        'One roommate is absent on one of the exchange dates.',
      );
    }
  }

  /// During creation, confirm that the selected row has not changed.
  static void checkSelection(DatedShiftsMap schedule, ExchangeSlot slot) {
    final shifts = schedule[slot.day] ?? const <CleaningShift>[];
    if (slot.index < 0 ||
        slot.index >= shifts.length ||
        !sameShift(shifts[slot.index], slot.shift)) {
      throw const ShiftExchangeException(
        'A shift has changed. Please select the shifts again.',
      );
    }
  }

  /// After creation, use the revision instead of the old list position.
  /// A different revision, deletion or completion invalidates the request.
  static ExchangeSlot resolve(DatedShiftsMap schedule, ExchangeSlot saved) {
    final shifts = schedule[saved.day] ?? const <CleaningShift>[];
    final revision = saved.shift.exchangeRevision;
    final matches = [
      for (var i = 0; i < shifts.length; i++)
        if (revision.isNotEmpty && shifts[i].exchangeRevision == revision) i,
    ];
    if (matches.length != 1 ||
        !sameShift(shifts[matches.single], saved.shift) ||
        shifts[matches.single].isCompleted) {
      throw const ShiftExchangeException(
        'This request is no longer valid: a shift was modified or removed.',
      );
    }
    return ExchangeSlot(
      day: saved.day,
      index: matches.single,
      shift: shifts[matches.single],
    );
  }

  /// Derive eligibility from the current group, not just the saved request.
  /// Only the actual participants' responses are stored as final decisions.
  static ExchangeStatus effectiveStatus(
    ShiftExchange exchange,
    ExchangeScheduleState? current,
    DateTime today,
  ) {
    if (exchange.status == 'accepted') return ExchangeStatus.accepted;
    if (exchange.status == 'declined') return ExchangeStatus.declined;
    if (exchange.status != 'pending') return ExchangeStatus.invalidated;
    if (!isFuture(exchange.offered.day, today) ||
        !isFuture(exchange.requested.day, today)) {
      return ExchangeStatus.expired;
    }
    if (current == null) return ExchangeStatus.checking;
    try {
      final first = resolve(current.schedule, exchange.offered);
      final second = resolve(current.schedule, exchange.requested);
      if (second.shift.assignedToUid != exchange.recipientUid) {
        return ExchangeStatus.invalidated;
      }
      validatePair(
        offered: first,
        requested: second,
        requesterUid: exchange.requesterUid,
        memberUids: current.memberUids,
        absences: current.absences,
        today: today,
      );
      return ExchangeStatus.pending;
    } on ShiftExchangeException {
      return ExchangeStatus.invalidated;
    }
  }

  static DatedShiftsMap swap(
    DatedShiftsMap schedule,
    ExchangeSlot offered,
    ExchangeSlot requested,
  ) {
    final updated = {
      for (final entry in schedule.entries) entry.key: [...entry.value],
    };
    updated[offered.day]![offered.index] = offered.shift.copyWith(
      assignedTo: requested.shift.assignedTo,
      assignedToUid: requested.shift.assignedToUid,
    );
    updated[requested.day]![requested.index] = requested.shift.copyWith(
      assignedTo: offered.shift.assignedTo,
      assignedToUid: offered.shift.assignedToUid,
    );
    return updated;
  }
}
