import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/models/calendar_group_data.dart';
import 'package:house_duties/models/cleaning_shift.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/providers/calendar_schedule_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';

const first = HomeGroup(id: 'a', name: 'First', location: 'Parma');
const second = HomeGroup(id: 'b', name: 'Second', location: 'Milano');

class TestGroups extends HomeGroupsNotifier {
  @override
  HomeGroupsState build() =>
      const HomeGroupsState(groups: [first, second], activeGroup: first);
}

void main() {
  test(
    'Calendar and derived notifier share group-specific snapshots',
    () async {
      final subscriptions = <String, int>{};
      final container = ProviderContainer(
        overrides: [
          homeGroupsProvider.overrideWith(TestGroups.new),
          for (final group in [first, second])
            calendarGroupDataForGroupProvider(group.id).overrideWith((ref) {
              subscriptions.update(
                group.id,
                (count) => count + 1,
                ifAbsent: () => 1,
              );
              return Stream.value(
                CalendarGroupData(
                  shifts: {
                    '2027-01-04': [
                      CleaningShift(
                        room: 'Room ${group.id}',
                        assignedTo: group.name,
                        assignedToUid: group.id,
                      ),
                    ],
                  },
                  members: [GroupMember(uid: group.id, name: group.name)],
                  absences: {
                    '2027-01-05': {group.id},
                  },
                ),
              );
            }),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(calendarScheduleProvider, (_, _) {});
      addTearDown(sub.close);

      final a = await container.read(
        calendarGroupDataForGroupProvider('a').future,
      );
      final b = await container.read(
        calendarGroupDataForGroupProvider('b').future,
      );

      expect(
        container.read(calendarScheduleProvider)['a']!.asData!.value,
        same(a.shifts),
      );
      expect(
        container.read(calendarScheduleProvider)['b']!.asData!.value,
        same(b.shifts),
      );
      expect(a.members.single.uid, 'a');
      expect(b.absences['2027-01-05'], {'b'});
      container.read(homeGroupsProvider.notifier).selectGroup(second);
      expect(
        container.read(calendarScheduleProvider)['b']!.asData!.value,
        same(b.shifts),
      );
      expect(subscriptions, {'a': 1, 'b': 1});
    },
  );
}
