import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/shift_exchange.dart';
import 'package:house_duties/utils/absence_shift_adjustment.dart';
import 'package:house_duties/utils/group_profile_data.dart';
import 'package:house_duties/utils/shift_exchange_logic.dart';
import 'package:house_duties/utils/shift_generator.dart';

const a = GroupMember(uid: 'a', name: 'Aurora');
const b = GroupMember(uid: 'b', name: 'Bianca');
const c = GroupMember(uid: 'c', name: 'Alessia');
const day = '2027-01-05';
const secondDay = '2027-01-06';
final today = DateTime(2027, 1, 4);
const first = CleaningShift(
  room: 'Kitchen',
  task: 'Clean sink',
  assignedTo: 'Aurora',
  assignedToUid: 'a',
  exchangeRevision: 'first',
);
const second = CleaningShift(
  room: 'Bathroom',
  assignedTo: 'Bianca',
  assignedToUid: 'b',
  exchangeRevision: 'second',
);
const offered = ExchangeSlot(day: day, index: 0, shift: first);
const requested = ExchangeSlot(day: secondDay, index: 0, shift: second);

ShiftExchange request({String status = 'pending'}) => ShiftExchange(
  id: 'exchange',
  requesterUid: 'a',
  recipientUid: 'b',
  offered: offered,
  requested: requested,
  status: status,
);

ExchangeScheduleState current({
  Map<String, List<CleaningShift>>? schedule,
  Set<String> members = const {'a', 'b', 'c'},
  Map<String, Set<String>> absences = const {},
}) => ExchangeScheduleState(
  schedule:
      schedule ??
      {
        day: [first],
        secondDay: [second],
      },
  memberUids: members,
  absences: absences,
);

Map<String, List<CleaningShift>> repair(
  Map<String, List<CleaningShift>> schedule, {
  Set<String> registered = const {'b', 'c'},
  Map<String, Set<String>> absences = const {},
}) => AbsenceShiftAdjustment.adjust(
  schedule: schedule,
  affectedDates: schedule.keys,
  today: today,
  members: [a, b, c],
  registeredUids: registered,
  absences: absences,
  repairInvalidOwners: true,
  fillUnassigned: true,
);

void main() {
  test(
    'Only memberUids are eligible for assignment, not local or stale names',
    () {
      final members = GroupProfileData.members({
        'memberUids': ['b'],
        'memberNames': {'b': 'Bianca', 'local_1': 'Manual', 'ghost': 'Old'},
        'roommates': ['Bianca', 'Manual', 'Old', 'Legacy'],
      });
      expect(ShiftGenerator.realRoommates(members).map((m) => m.uid), ['b']);
      expect(members.where((m) => !m.isRegistered).length, 3);
      expect(members.first.toJson(), {'uid': 'b', 'name': 'Bianca'});
    },
  );

  test('Removing a member redistributes future unfinished work fairly', () {
    final past = first;
    final done = first.copyWith(isCompleted: true);
    final changes = repair({
      '2027-01-03': [past],
      day: [first, first.copyWith(room: 'Balcony'), done],
    });
    expect(changes.keys, [day]);
    expect(changes[day]!.take(2).map((s) => s.assignedToUid).toSet(), {
      'b',
      'c',
    });
    expect(changes[day]!.first.task, 'Clean sink');
    expect(changes[day]!.first.exchangeRevision, isEmpty);
    expect(identical(changes[day]!.last, done), isTrue);
    expect(repair(changes), isEmpty);
  });

  test(
    'No available replacement leaves task unassigned; returning fills it',
    () {
      final changes = repair(
        {
          day: [first],
        },
        absences: {
          day: {'b', 'c'},
        },
      );
      final unassigned = changes[day]!.single;
      expect(unassigned.isUnassigned, isTrue);
      expect(unassigned.scheduleSubtitle, contains('Clean sink'));
      expect(unassigned.scheduleSubtitle, contains('Unassigned'));
      final filled = repair(changes, registered: {'b'});
      expect(filled[day]!.single.assignedToUid, 'b');
      expect(filled[day]!.single.task, 'Clean sink');
    },
  );

  test('Old name-only assignment receives correct UID when unambiguous', () {
    const old = CleaningShift(room: 'Kitchen', assignedTo: 'Bianca');
    expect(
      repair({
        day: [old],
      })[day]!.single.assignedToUid,
      'b',
    );
  });

  test('Manual assignment cannot target an unregistered member', () {
    expect(
      () => AbsenceShiftAdjustment.validateDayChange(
        previous: [],
        next: [first],
        absent: {},
        members: [a, b],
        registeredUids: {'b'},
      ),
      throwsA(isA<InvalidShiftAssignmentException>()),
    );
  });

  test('Manual unassigned shift is allowed only if no registered member is available', () {
    const unassigned = CleaningShift(room: 'Kitchen', assignedTo: '');
    void validate(Set<String> absent) =>
        AbsenceShiftAdjustment.validateDayChange(
          previous: [],
          next: [unassigned],
          absent: absent,
          members: [b],
          registeredUids: {'b'},
        );
    expect(() => validate({'b'}), returnsNormally);
    expect(() => validate({}), throwsA(isA<InvalidShiftAssignmentException>()));
  });

  test('Pending exchange requires a current valid calendar', () {
    expect(
      ShiftExchangeLogic.effectiveStatus(request(), null, today),
      ExchangeStatus.checking,
    );
    expect(
      ShiftExchangeLogic.effectiveStatus(request(), current(), today),
      ExchangeStatus.pending,
    );
    expect(
      ShiftExchangeLogic.effectiveStatus(
        request(),
        current(
          schedule: {
            day: [second, first],
            secondDay: [second],
          },
        ),
        today,
      ),
      ExchangeStatus.pending,
    );
  });

  test(
    'Deleted, edited, completed or reassigned shift invalidates exchange',
    () {
      for (final replacement in [
        <CleaningShift>[],
        [first.copyWith(room: 'Living room')],
        [first.copyWith(isCompleted: true)],
        [first.copyWith(assignedTo: 'Alessia', assignedToUid: 'c')],
      ]) {
        expect(
          ShiftExchangeLogic.effectiveStatus(
            request(),
            current(
              schedule: {
                day: replacement,
                secondDay: [second],
              },
            ),
            today,
          ),
          ExchangeStatus.invalidated,
        );
      }
    },
  );

  test(
    'Removed participant and absence on either date invalidate exchange',
    () {
      expect(
        ShiftExchangeLogic.effectiveStatus(
          request(),
          current(members: {'a', 'c'}),
          today,
        ),
        ExchangeStatus.invalidated,
      );
      for (final absent in [
        {'a'},
        {'b'},
      ]) {
        for (final date in [day, secondDay]) {
          expect(
            ShiftExchangeLogic.effectiveStatus(
              request(),
              current(absences: {date: absent}),
              today,
            ),
            ExchangeStatus.invalidated,
          );
        }
      }
    },
  );

  test(
    'Date of first shift expires pending request; responses are historical',
    () {
      final firstDay = DateTime(2027, 1, 5);
      expect(
        ShiftExchangeLogic.effectiveStatus(request(), current(), firstDay),
        ExchangeStatus.expired,
      );
      expect(
        ShiftExchangeLogic.effectiveStatus(
          request(status: 'accepted'),
          null,
          firstDay,
        ),
        ExchangeStatus.accepted,
      );
      expect(
        ShiftExchangeLogic.effectiveStatus(
          request(status: 'declined'),
          null,
          firstDay,
        ),
        ExchangeStatus.declined,
      );
    },
  );
}
