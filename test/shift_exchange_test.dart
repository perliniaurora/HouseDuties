import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/shift_exchange.dart';
import 'package:house_duties/utils/shift_exchange_logic.dart';

const first = CleaningShift(
  room: 'Kitchen',
  assignedTo: 'Aurora',
  assignedToUid: 'aurora',
  exchangeRevision: 'aaaaaaaaaaaaaaaaaaaa',
);
const second = CleaningShift(
  room: 'Bathroom',
  assignedTo: 'Bianca',
  assignedToUid: 'bianca',
  exchangeRevision: 'bbbbbbbbbbbbbbbbbbbb',
);
const offered = ExchangeSlot(day: '2026-12-22', index: 0, shift: first);
const requested = ExchangeSlot(day: '2026-12-24', index: 0, shift: second);

void main() {
  test('legacy shifts decode without a revision', () {
    final old = CleaningShift.fromJson({
      'room': 'Kitchen',
      'assignedTo': 'Aurora',
      'assignedToUid': 'aurora',
    });
    expect(old.exchangeRevision, '');
    expect(old.toJson().containsKey('exchangeRevision'), isFalse);
  });

  test('exchange request snapshots serialize correctly', () {
    const exchange = ShiftExchange(
      id: 'request',
      requesterUid: 'aurora',
      recipientUid: 'bianca',
      offered: offered,
      requested: requested,
    );
    final decoded = ShiftExchange.fromJson(exchange.id, exchange.toJson());
    expect(decoded.toJson(), exchange.toJson());
  });

  test('only own future incomplete shifts can be offered', () {
    final today = DateTime(2026, 12, 21);
    expect(ShiftExchangeLogic.canOffer(offered, 'aurora', today), isTrue);
    expect(ShiftExchangeLogic.canOffer(offered, 'bianca', today), isFalse);
    expect(
      ShiftExchangeLogic.canOffer(offered, 'aurora', DateTime(2026, 12, 22)),
      isFalse,
    );
    final done = ExchangeSlot(
      day: offered.day,
      index: 0,
      shift: first.copyWith(isCompleted: true),
    );
    expect(ShiftExchangeLogic.canOffer(done, 'aurora', today), isFalse);
  });

  test('both roommates must be available on the exchanged dates', () {
    expect(ShiftExchangeLogic.available(offered, requested, {}), isTrue);
    expect(
      ShiftExchangeLogic.available(offered, requested, {
        offered.day: {'bianca'},
      }),
      isFalse,
    );
    expect(
      ShiftExchangeLogic.available(offered, requested, {
        requested.day: {'aurora'},
      }),
      isFalse,
    );
  });

  test('only actual group members are eligible', () {
    expect(
      () => ShiftExchangeLogic.validatePair(
        offered: offered,
        requested: requested,
        requesterUid: 'aurora',
        memberUids: {'aurora'},
        absences: {},
        today: DateTime(2026, 12, 21),
      ),
      throwsA(isA<ShiftExchangeException>()),
    );
  });

  test(
    'resolve finds the same revision even when an unrelated shift moves it',
    () {
      final slot = ShiftExchangeLogic.resolve({
        offered.day: [
          const CleaningShift(room: 'Balcony', assignedTo: 'Other'),
          first,
        ],
      }, offered);
      expect(slot.index, 1);
    },
  );

  test('completed then uncompleted shift invalidates an old request', () {
    final changed = first
        .copyWith(isCompleted: true)
        .copyWith(isCompleted: false);
    expect(changed.exchangeRevision, '');
    expect(
      () => ShiftExchangeLogic.resolve({
        offered.day: [changed],
      }, offered),
      throwsA(isA<ShiftExchangeException>()),
    );
  });

  test('edited then restored room invalidates an old request', () {
    final changed = first
        .copyWith(room: 'Living room')
        .copyWith(room: 'Kitchen');
    expect(
      () => ShiftExchangeLogic.resolve({
        offered.day: [changed],
      }, offered),
      throwsA(isA<ShiftExchangeException>()),
    );
  });

  test('deleted or duplicated revision cannot be accepted', () {
    expect(
      () => ShiftExchangeLogic.resolve({}, offered),
      throwsA(isA<ShiftExchangeException>()),
    );
    expect(
      () => ShiftExchangeLogic.resolve({
        offered.day: [first, first],
      }, offered),
      throwsA(isA<ShiftExchangeException>()),
    );
  });

  test('stale selection cannot be submitted', () {
    expect(
      () => ShiftExchangeLogic.checkSelection({
        offered.day: [second],
      }, offered),
      throwsA(isA<ShiftExchangeException>()),
    );
  });

  test('swap changes only assignees and invalidates earlier requests', () {
    final calendar = {
      offered.day: [first],
      requested.day: [second],
    };
    final swapped = ShiftExchangeLogic.swap(calendar, offered, requested);
    expect(swapped[offered.day]!.single.assignedToUid, 'bianca');
    expect(swapped[requested.day]!.single.assignedToUid, 'aurora');
    expect(swapped[offered.day]!.single.room, 'Kitchen');
    expect(swapped[requested.day]!.single.room, 'Bathroom');
    expect(swapped[offered.day]!.single.exchangeRevision, '');
    expect(calendar[offered.day]!.single.assignedToUid, 'aurora');
  });

  test('swapping two shifts on the same day preserves both rows', () {
    const sameDay = ExchangeSlot(day: '2026-12-22', index: 1, shift: second);
    final swapped = ShiftExchangeLogic.swap(
      {
        offered.day: [first, second],
      },
      offered,
      sameDay,
    );
    expect(swapped[offered.day]!.map((s) => s.assignedToUid).toList(), [
      'bianca',
      'aurora',
    ]);
    expect(swapped[offered.day]!.map((s) => s.room).toList(), [
      'Kitchen',
      'Bathroom',
    ]);
  });
}
