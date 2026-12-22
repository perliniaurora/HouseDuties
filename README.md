# HouseDuties
A mobile application for managing shared household chores, cleaning schedules and shopping lists among roommates.

## Italian public holidays

Schedule uses the [Nager.Date Community REST API v4](https://nagerholidays.com/api)
(`GET /api/v4/Holidays/IT/{year}`) for nationwide Italian public holidays.
The app fetches each displayed year and caches successful responses in memory.
No API key or additional Firebase service is required for this non-commercial project.

- Week and month views mark public holidays independently of roommate colors.
- Auto-generate optionally avoids those dates for new shifts; existing dates are retained.
- Manual shift creation and editing warn about public holidays without forbidding them.
- If holiday data is unavailable, holiday-aware generation stops before writing
  to Firestore. Manual scheduling and generation without holiday avoidance remain available.

The feature currently uses Italy for every group, rather than inferring a country
from a group's free-text location.

## Adaptive phone and tablet layout

The same Flutter application supports Android phones/tablets and iPhone/iPad.
The layout responds to the actual available logical width (including rotation
and narrower windows), rather than detecting device model names.

- Below 840 logical pixels, the five original destinations use the bottom
  navigation bar. At 840 pixels and above, a scrollable navigation rail is used.
- Home, Schedule, Weather and Balances use two panes when each has enough space.
  Tasks, Shopping List and purchase history use variable-height card rows.
- Forms and auxiliary pages have centered width limits. The existing app themes,
  group synchronization, account data, notifications, holidays and shift
  assignment logic are unchanged.
- The iOS project already targets iPhone and iPad and supports iPad orientations.
  Android uses the same resizable activity and Dart code.

Run `flutter test test/tablet_layout_test.dart test/home_theme_and_group_switch_test.dart`
for layout and resizing regression tests. Verify portrait and landscape on an
Android tablet emulator and an iPad device (or simulator on macOS), in light
and dark mode. Also run the complete `flutter test` suite.
