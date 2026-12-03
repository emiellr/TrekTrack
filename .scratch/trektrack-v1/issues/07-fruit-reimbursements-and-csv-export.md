# 07: Fruit Reimbursements Monthly Overview and CSV Export

**What to build:** Add a Fruit Reimbursements screen powered by a PocketBase monthly summary SQL View so both `Member`s and management can see claimable `Fruit Total` amounts grouped by month and `Member` (`open` vs `reimbursed`). Users can inspect and download linked receipt photos, export a month's summary to CSV for Mett accounting, and `Admin`s can mark `Fruit Reimbursement`s as `reimbursed` individually or in bulk per `Member`/month.

**Blocked by:** 05: Receipt Photos and Fruit-Only Receipts, 06: Receipt History, Editing, and Reimbursement Lock

**Status:** ready-for-agent

- [ ] PocketBase SQL View aggregates monthly `Fruit Reimbursement` totals per `Member` split by `open` and `reimbursed` status
- [ ] Fruit Reimbursements screen displays a month selector with per-`Member` totals, expandable underlying `Receipt`s, and direct viewing/downloading of attached receipt photos
- [ ] `Admin`s can mark individual `Receipt`s or all `open` `Receipt`s for a `Member` in a selected month as `reimbursed` (and revert if needed); non-`Admin`s cannot change status (enforced server-side)
- [ ] CSV export downloads a clean accounting-ready file for the selected month containing `Member`, date, `Fruit Total`, status, and reference
- [ ] PocketBase API tests verify monthly aggregation accuracy and `Admin`-only status transitions
- [ ] Flutter widget tests verify month switching, `Admin` bulk mark-as-reimbursed, and CSV export generation
