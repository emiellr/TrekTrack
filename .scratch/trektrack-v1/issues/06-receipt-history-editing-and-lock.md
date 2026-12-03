# 06: Receipt History, Editing, and Reimbursement Lock

**What to build:** Add a filterable History screen listing all `Receipt`s (newest first) with a detail view showing full breakdown, receipt photo (if present), and `created_by` / `updated_by` audit info. Any `Member` can edit or delete any `Receipt` as long as its `Fruit Reimbursement` status is `open`; once an `Admin` marks it `reimbursed`, only an `Admin` can edit or delete it (enforced server-side per ADR-0005).

**Blocked by:** 02: Equal-Split Receipt Entry and Live Lunch Balance

**Status:** ready-for-agent

- [ ] History screen lists `Receipt`s in reverse chronological order with filters by month and `Payer`
- [ ] Selecting a `Receipt` opens a detail view showing date, `Payer`, `Participant`s, `Lunch Total`, `Personal Extra`s, `Fruit Total`, `Fruit Reimbursement` status, note, photo, and `created_by`/`updated_by`
- [ ] Any `Member` can edit or delete any `Receipt` whose `Fruit Reimbursement` status is `open`, and edits immediately recalculate `Lunch Balance`s
- [ ] Server-side rules/`pb_hooks` record `created_by` and `updated_by`, and reject edits or deletions by non-`Admin`s when `Fruit Reimbursement` status is `reimbursed`
- [ ] UI hides or disables edit/delete actions for non-`Admin`s on `reimbursed` `Receipt`s with a clear Dutch explanation
- [ ] PocketBase API tests verify audit fields, `Member` edit/delete on `open` `Receipt`s, rejection on `reimbursed` `Receipt`s, and `Admin` override
- [ ] Flutter widget tests verify History filtering, editing a `Receipt`, and locked state rendering for `Member` vs `Admin`
