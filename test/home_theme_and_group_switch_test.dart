import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_duties/app/app_theme.dart';
import 'package:house_duties/models/account_profile.dart';
import 'package:house_duties/models/group_data.dart';
import 'package:house_duties/models/group_member.dart';
import 'package:house_duties/models/home_group.dart';
import 'package:house_duties/models/home_groups_state.dart';
import 'package:house_duties/models/house_activity.dart';
import 'package:house_duties/models/shift_exchange.dart';
import 'package:house_duties/providers/account_profile_provider.dart';
import 'package:house_duties/providers/session_providers.dart';
import 'package:house_duties/providers/group_absences_provider.dart';
import 'package:house_duties/providers/group_members_provider.dart';
import 'package:house_duties/providers/home_groups_provider.dart';
import 'package:house_duties/providers/house_activity_provider.dart';
import 'package:house_duties/providers/shift_exchange_provider.dart';
import 'package:house_duties/screens/home/home_page.dart';
import 'package:house_duties/utils/schedule_dates.dart';

const _first = HomeGroup(id: 'a', name: 'Our sweet home', location: 'Parma');
const _second = HomeGroup(id: 'b', name: 'Second home', location: 'Milano');

class _TestGroups extends HomeGroupsNotifier {
  @override
  HomeGroupsState build() =>
      const HomeGroupsState(groups: [_first, _second], activeGroup: _first);
}

class _TestMembers extends GroupMembersNotifier {
  @override
  GroupMembersMap build() => const {
    'a': [
      GroupMember(uid: 'bianca', name: 'Bianca', avatarCode: 'avatar:plum:pet'),
      GroupMember(uid: 'aurora', name: 'Aurora'),
      GroupMember(
        uid: 'alessia',
        name: 'Alessia',
        avatarCode: 'avatar:ochre:sun',
      ),
    ],
    'b': [
      GroupMember(uid: 'bianca', name: 'Bianca', avatarCode: 'avatar:plum:pet'),
    ],
  };

  void changeBiancaAvatar() {
    state = {
      ...state,
      'a': [
        for (final m in state['a']!)
          if (m.uid == 'bianca')
            const GroupMember(
              uid: 'bianca',
              name: 'Bianca',
              avatarCode: 'avatar:terracotta:star',
            )
          else
            m,
      ],
    };
  }
}

class _TestProfile extends AccountProfileNotifier {
  @override
  AccountProfile build() => const AccountProfile(name: 'Bianca');
}

void main() {
  test('Light and dark use the approved neutral backgrounds and accents', () {
    final light = AppTheme.light;
    final dark = AppTheme.dark;

    expect(light.scaffoldBackgroundColor, const Color(0xFFFFFFFF));
    expect(light.cardColor, const Color(0xFFFAF9F7));
    expect(light.colorScheme.primary, const Color(0xFF39796A));
    expect(light.colorScheme.secondary, const Color(0xFFDF9250));
    expect(light.colorScheme.secondaryContainer, const Color(0xFFF7EFE5));
    expect(dark.scaffoldBackgroundColor, const Color(0xFF141414));
    expect(dark.cardColor, const Color(0xFF242424));
    expect(dark.colorScheme.primary, const Color(0xFF92C8B7));
    expect(dark.colorScheme.secondary, const Color(0xFFEEB07D));
    expect(dark.colorScheme.secondaryContainer, const Color(0xFF3B3028));
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Home switches groups and refreshes availability in $mode', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(390, 844));
      final today = ScheduleDates.key(DateTime.now());
      final controller = ScrollController();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('bianca'),
            homeGroupsProvider.overrideWith(_TestGroups.new),
            groupMembersProvider.overrideWith(_TestMembers.new),
            accountProfileProvider.overrideWith(_TestProfile.new),
            groupAbsencesForGroupProvider('a').overrideWith(
              (ref) => Stream.value(<String, Set<String>>{
                today: {'alessia'},
              }),
            ),
            groupAbsencesForGroupProvider('b').overrideWith(
              (ref) => Stream.value(<String, Set<String>>{
                today: {'bianca'},
              }),
            ),
            for (final id in ['a', 'b']) ...[
              incomingShiftExchangesProvider(id)
                  .overrideWith((ref) => Stream.value(<ShiftExchange>[])),
              outgoingShiftExchangesProvider(id)
                  .overrideWith((ref) => Stream.value(<ShiftExchange>[])),
              houseActivityProvider(id)
                  .overrideWith((ref) => Stream.value(<HouseActivity>[])),
            ],
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => HomePage(
                  activeGroup: ref.watch(homeGroupsProvider).activeGroup,
                  scrollController: controller,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Our sweet home'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('House activity')).dy,
        greaterThan(tester.getTopLeft(find.text('Our household')).dy),
      );
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('House activity')).dy,
        closeTo(tester.getTopLeft(find.text('Our household')).dy, 1),
      );
      expect(
        tester.getTopLeft(find.text('House activity')).dx,
        greaterThan(tester.getTopLeft(find.text('Our household')).dx),
      );
      expect(find.text('Available'), findsNWidgets(2));
      expect(find.byIcon(Icons.pets_outlined), findsOneWidget);
      expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
      expect(find.text('Absent'), findsOneWidget);
      final absent = tester.widget<Text>(find.text('Absent'));
      expect(
        absent.style?.color,
        mode == ThemeMode.dark
            ? const Color(0xFFEEB07D)
            : const Color(0xFFA65F2B),
      );

      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Switch'),
      );
      expect(
        button.style?.backgroundColor?.resolve({}),
        const Color(0xFFDF9250),
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomePage)),
      );
      (container.read(groupMembersProvider.notifier) as _TestMembers)
          .changeBiancaAvatar();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.pets_outlined), findsNothing);
      expect(find.byIcon(Icons.star_outline), findsOneWidget);
      expect(find.text('Available'), findsNWidgets(2));

      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();
      expect(find.text('Switch group'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Our sweet home'), findsOneWidget);

      await tester.tap(find.text('Switch'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('switch-group-b')));
      await tester.pumpAndSettle();

      expect(find.text('Second home'), findsOneWidget);
      expect(find.text('Our sweet home'), findsNothing);
      expect(find.text('Available'), findsNothing);
      expect(find.text('Absent'), findsOneWidget);
      expect(find.text('Alessia'), findsNothing);
      expect(find.byIcon(Icons.pets_outlined), findsOneWidget);
      expect(find.byIcon(Icons.wb_sunny_outlined), findsNothing);
      expect(find.text('No pending shift exchanges.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });
  }
}
