# TrekTrack v1 Specification

**Status:** ready-for-agent

## Problem Statement

Every working day, Mett employees walk together to Albert Heijn to buy lunch groceries and office fruit. They rotate who pays so that everyone ends up paying roughly the same net amount over time, with whoever currently has the lowest balance paying next. Lunch is paid for by the employees themselves, while office fruit is reimbursed by Mett and must be tracked separately so it does not distort lunch balances.

Without a dedicated tool, it is hard to see at the supermarket checkout who among today's group is next to pay, easy to introduce unfairness for part-timers, vacationers, or new hires, and tedious for both employees and management to collect and reimburse monthly fruit expenses.

## Solution

TrekTrack is a Dutch, mobile-first Flutter Web app (PWA-ready and responsive on desktop) backed by PocketBase. At the supermarket, any `Member` can select who is joining today's lunch run to immediately see which `Participant` has the lowest `Lunch Balance` and jump straight into recording the `Receipt` with those `Participant`s and suggested `Payer` pre-filled.

`Lunch Total` costs are split across that day's `Participant`s (equally by default, with optional `Personal Extra` amounts) using a zero-sum net `Lunch Balance`, while `Fruit Total` amounts are stored separately for monthly `Fruit Reimbursement` tracking, photo verification, and CSV export for Mett accounting. The data model is prepared from day one for future OCR scanning and Albert Heijn API receipt imports without requiring a breaking schema refactor.

## User Stories

1. As a `Member`, I want to sign in with my email and password and stay signed in across page reloads, so that I can quickly open TrekTrack at the supermarket without logging in every day.
2. As an `Admin`, I want public self-registration disabled so only `Admin`s can create or invite `Member` accounts, so that Mett's internal lunch data stays private to employees.
3. As a `Member`, I want to see all active `Member`s sorted from lowest to highest `Lunch Balance` on the dashboard, so that I always have a transparent overview of everyone's standing.
4. As a `Member`, I want to tap who is joining today's grocery run in an interactive *"Wie gaat er mee?"* selector on the dashboard, so that people who are working from home or on vacation are excluded from today's turn.
5. As a `Member`, I want TrekTrack to immediately highlight which selected `Participant` has the lowest `Lunch Balance`, so that we know in seconds who should pay at the checkout.
6. As a `Member`, I want a 1-click *"Bonnetje invullen"* button from the dashboard selection, so that the `Receipt` form opens with today's `Participant`s and suggested `Payer` already pre-filled.
7. As a `Member`, I want to record a `Receipt` on behalf of another `Payer`, so that anyone in the group can enter the `Receipt` if the `Payer` forgot their phone or is busy.
8. As a `Member`, I want to enter a `Receipt`'s date, `Payer`, `Participant`s, `Lunch Total`, optional `Fruit Total`, and optional note in a few taps, so that recording daily groceries takes under 15 seconds.
9. As a `Member`, I want the `Lunch Total` to be split equally across all `Participant`s by default, so that routine shared lunches require minimal input.
10. As a `Member`, I want to add an optional `Personal Extra` for a specific `Participant` (such as an individual snack or sushi), so that personal items are subtracted from the `Shared Pool` and charged only to that `Participant`.
11. As a `Member`, I want to see a live preview of each `Participant`'s exact share before saving a `Receipt`, so that I can verify the split is accurate before submitting.
12. As a `Member`, I want `Fruit Total` amounts to be completely excluded from everyone's `Lunch Balance`, so that buying office fruit never distorts who pays for lunch next.
13. As a `Member`, I want to record a fruit-only `Receipt` (`Lunch Total` of €0 and `Fruit Total` > €0) without selecting lunch `Participant`s, so that standalone fruit purchases are still tracked for reimbursement.
14. As a `Member`, I want to optionally attach a photo of the physical receipt from my phone camera or gallery when recording a `Receipt`, so that proof of purchase is preserved for fruit reimbursement and transparency.
15. As a `Member`, I want a gentle, non-blocking reminder if I enter a `Fruit Total` without attaching a receipt photo, so that I remember to include proof for Mett's accounting without being blocked if I lost the paper slip.
16. As a `Member`, I want the option to add individual `Receipt Item` lines when entering a `Receipt`, so that detailed breakdowns are already supported alongside fast total-only entry.
17. As a `Member`, I want the dashboard and history to update in realtime when a colleague submits or edits a `Receipt`, so that everyone sees the latest `Lunch Balance` without refreshing the browser.
18. As a `Member`, I want to browse a filterable History of all `Receipt`s and `Settlement`s, so that I can verify past lunch runs and see how my `Lunch Balance` was calculated.
19. As a `Member`, I want to open any `Receipt` to view its full breakdown, attached photo, and who created and last edited it (`created_by` / `updated_by`), so that all entries remain transparent and auditable.
20. As a `Member`, I want to edit or delete any `Receipt` whose `Fruit Reimbursement` status is still `open`, so that anyone on the team can quickly fix a typo without waiting for an `Admin`.
21. As a `Member`, I want `Receipt`s whose `Fruit Reimbursement` has already been marked `reimbursed` to be locked against non-`Admin` edits, so that finalized accounting figures cannot be accidentally altered.
22. As a `Member`, I want to see my own monthly `Fruit Reimbursement` totals and whether they are `open` or `reimbursed`, so that I know how much Mett owes me each month.
23. As an `Admin` (or management), I want a monthly `Fruit Reimbursement` overview grouped by `Member`, so that I can easily see how much each employee should be reimbursed each month.
24. As an `Admin`, I want to view and download the receipt photos attached to a `Member`'s monthly fruit expenses, so that I can verify claims for Mett's bookkeeping.
25. As an `Admin`, I want to mark `Fruit Reimbursement`s as `reimbursed` either per individual `Receipt` or in bulk per `Member` and month, so that monthly payouts are fast to process.
26. As an `Admin`, I want to export a month's `Fruit Reimbursement` overview to CSV, so that I can import or archive it in Mett's accounting workflow.
27. As an `Admin`, I want to create and invite new `Member`s and manage `Member`/`Admin` roles, so that onboarding new colleagues is self-contained inside TrekTrack.
28. As an `Admin`, I want to archive departing employees as `Archived Member`s, so that they no longer appear in daily lunch selectors while all historical `Receipt`s, `Settlement`s, and `Fruit Reimbursement`s remain intact.
29. As an `Admin`, I want to record `Settlement`s (signed adjustments with date and reason), so that I can import opening balances from an existing list or clear a `Member`'s `Lunch Balance` when they leave Mett.
30. As a `Member`, I want to see compact lunch statistics (number of times paid as lunch `Payer` and average lunch cost per `Participant`), so that we have fun, useful insight into our lunch habits without cluttering the app.
31. As a `Member`, I want to switch between light and dark mode and install TrekTrack on my phone home screen as a PWA, so that it feels native and comfortable to use at any time of day.

## Implementation Decisions

- **Monorepo architecture (ADR-0002)**: Split cleanly into a Flutter Web application (Riverpod for state management, GoRouter for navigation, Material 3 UI in Dutch with light/dark theme and PWA manifest, official PocketBase Dart SDK) and a PocketBase backend. Local development and testing run without containerization; Kubernetes deployment configuration is deferred.
- **Zero-sum net `Lunch Balance` in integer cents (ADR-0001, ADR-0003)**: All monetary amounts are stored as integer cents. For every `Receipt` with `Lunch Total` > 0:
  - `Shared Pool = Lunch Total - sum(Personal Extras)`.
  - Each `Participant` receives `floor(Shared Pool / N) + Personal Extra`, and the remainder (`Shared Pool mod N` cents) is distributed 1 cent at a time deterministically across `Participant`s ordered by ID so `sum(debits) == Lunch Total` always holds.
  - The `Payer` is credited `+Lunch Total`.
- **Server-side schema, invariants, and read models (ADR-0003)**:
  - Database schema is managed exclusively through version-controlled PocketBase `pb_migrations`.
  - Core collections: `users` (extended with `role`: `member` | `admin`, `archived`: bool), `receipts` (date, `payer`, `lunch_cents`, `fruit_cents`, `fruit_status`: `open` | `reimbursed`, `photo`, `note`, `source`: `manual` | `ocr` | `ah_api`, unique-when-set `external_id`, `created_by`, `updated_by`), `receipt_participants` (`receipt`, `member`, `personal_extra_cents`, `share_cents`), `receipt_items` (`receipt`, `name`, `amount_cents`, `quantity`, `category`: `lunch` | `fruit` | `other`, optional `assigned_to`), and `settlements` (`member`, `amount_cents`, `date`, `note`, `created_by`).
  - PocketBase `pb_hooks` enforce all write invariants server-side: non-negative amounts, at least one of `lunch_cents` or `fruit_cents` > 0, `lunch_cents` > 0 requires ≥ 1 active `Participant`, `Personal Extra`s belong to listed `Participant`s and sum to ≤ `lunch_cents`, `Archived Member`s rejected on new `Receipt`s, automatic population of `created_by`/`updated_by`, and server-side calculation/verification of `share_cents`.
  - PocketBase SQL Views expose read models: `member_balances` (aggregating `receipts`, `receipt_participants`, and `settlements` per `Member`), `monthly_fruit_summary` (aggregating `fruit_cents` per `Member` and `YYYY-MM` split by `open`/`reimbursed`), and `lunch_statistics` (times paid as lunch `Payer` and average lunch cost per `Participant`, excluding `Settlement`s and fruit-only `Receipt`s).
- **Line-item-ready receipt model (ADR-0004)**: `receipt_items`, `source`, and `external_id` ship in the initial migration so OCR scanning and Albert Heijn API imports can plug into the same backend collections later without breaking migrations.
- **Auth and trust-based permissions with reimbursement lock (ADR-0005)**:
  - Email/password auth via PocketBase; `users` creation is restricted to `Admin`s (public registration disabled).
  - Any authenticated `Member` can create `Receipt`s (for any active `Payer`), and edit/delete any `Receipt` while `fruit_status == "open"`.
  - Only `Admin`s can change `fruit_status`, edit/delete `Receipt`s with `fruit_status == "reimbursed"`, manage/archive `Member`s, or create/edit/delete `Settlement`s.
- **Realtime updates**: The Flutter app subscribes to PocketBase SSE events on `receipts` and `settlements` to refresh `member_balances`, History, and statistics automatically.
- **Clean repository seam in Flutter**: All PocketBase SDK calls are encapsulated behind a single repository interface injected via Riverpod, keeping UI and state logic decoupled from network/SDK details.

## Testing Decisions

- **What makes a good test**: Tests verify external behavior and domain invariants from the caller's perspective, never internal implementation details, private helpers, or widget tree internals.
- **Backend seam — PocketBase HTTP API integration tests**:
  - Run against an ephemeral PocketBase instance loaded with the real `pb_migrations`, `pb_hooks`, and SQL Views, exercising the HTTP API as authenticated `Member` and `Admin` actors.
  - Cover: disabled public registration, role enforcement, zero-sum `Lunch Balance` math and cent rounding, `Personal Extra` validation, fruit-only `Receipt`s, photo upload/retrieval, `Receipt Item` persistence and `external_id` uniqueness, `created_by`/`updated_by` audit fields, `reimbursed` edit/delete lock, monthly fruit summary view, `Archived Member` rejection on new `Receipt`s, `Settlement` balance adjustments, and lunch statistics accuracy.
- **Frontend seam — Flutter widget tests against an in-memory repository fake**:
  - Exercise real screens, GoRouter navigation, and Riverpod state providers through the single repository seam.
  - Cover: login/logout flow, Dashboard *"Wie gaat er mee?"* payer highlighting and 1-click pre-fill, `Receipt` creation/editing with live `Personal Extra` split preview, fruit-without-photo reminder, fruit-only `Receipt` submission, History filtering and locked-state UI for `Member` vs `Admin`, `Fruit Reimbursement` monthly view + bulk mark-as-reimbursed + CSV export, `Admin` `Member`/archiving/`Settlement` flows, and compact statistics rendering.
- **Prior art**: Greenfield repository; Ticket 01 establishes both test harnesses as the template for all subsequent tickets.

## Out of Scope

- OCR receipt scanning and automatic line-item extraction from receipt photos (schema and photo upload are prepared, OCR processing is deferred).
- Albert Heijn API integration and bonus-card receipt importing (schema `source` and `external_id` are prepared, API client is deferred).
- External SSO / OAuth2 setup (Microsoft Entra ID / Google Workspace — easy to enable in PocketBase later, email/password is used in v1).
- Kubernetes deployment manifests, Helm charts, and containerization config.
- Chat/webhook notifications (Slack / Microsoft Teams reminders).
- Native iOS / Android app store builds (Flutter Web PWA covers mobile).

## Further Notes

- Canonical domain terms are maintained in `GLOSSARY.md`; architectural trade-offs are recorded in `docs/adr/0001` through `0005`.
- Implementation is broken into 9 vertical-slice tickets under `.scratch/trektrack-v1/issues/`, starting with Ticket `01`.
- Local dev environment note: `flutter` and `pocketbase` are not yet installed on the host `PATH` and will need to be available locally before executing Ticket `01` tests.
