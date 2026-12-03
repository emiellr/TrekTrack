# 08: Admin Member Management, Archiving, and Settlements

**What to build:** Add an `Admin`-only Management screen to create/invite new `Member`s, update `Member`/`Admin` roles, archive former employees as `Archived Member`s (hiding them from the dashboard selector and new `Receipt`s while preserving full historical accuracy), and record `Settlement`s (for opening balances or offboarding transfers) that adjust `Lunch Balance`s and appear in History.

**Blocked by:** 02: Equal-Split Receipt Entry and Live Lunch Balance

**Status:** ready-for-agent

- [ ] `Admin` screen is accessible only to `Admin`s and enforced server-side on all management endpoints
- [ ] `Admin`s can create/invite new `Member`s, toggle `member`/`admin` roles, and archive/unarchive `Member`s
- [ ] `Archived Member`s are excluded from the dashboard *"Wie gaat er mee?"* selector and new `Receipt` pickers, while remaining visible in past `Receipt`s, History, and `Fruit Reimbursement` records
- [ ] `Admin`s can record a `Settlement` (target `Member`, signed amount in cents, date, reason/note) which is included in the `member_balances` SQL View and displayed in History alongside `Receipt`s
- [ ] PocketBase API tests verify `Admin`-only enforcement, `Archived Member` rejection on new `Receipt`s, and `Settlement` impact on `Lunch Balance`
- [ ] Flutter widget tests verify creating/archiving a `Member` and recording a `Settlement`
