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
