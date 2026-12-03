# 02: Equal-Split Receipt Entry and Live Lunch Balance

**What to build:** A `Member` can record a `Receipt` (date, `Payer` — including on behalf of another `Member` — `Participant`s, `Lunch Total`, optional `Fruit Total`, and optional note). PocketBase validates the `Receipt` server-side in integer cents, splits the `Lunch Total` equally across `Participant`s with deterministic zero-sum cent rounding, excludes `Fruit Total` from `Lunch Balance`, and exposes live balances through a SQL View. The dashboard updates in realtime via PocketBase SSE and sorts active `Member`s from lowest (most negative) to highest `Lunch Balance`.

**Blocked by:** 01: Walking Skeleton — Auth, Navigation Shell, and Member List

**Status:** ready-for-agent

- [ ] `Receipt` form allows selecting date, `Payer`, `Participant`s, `Lunch Total`, optional `Fruit Total`, and optional note
- [ ] Server-side `pb_hooks` store amounts in integer cents, reject negative totals or `Lunch Total` > 0 with zero `Participant`s, and distribute any rounding remainder deterministically so all `Lunch Balance`s sum to €0,00
- [ ] PocketBase SQL View computes each `Member`'s `Lunch Balance` (`+Lunch Total` as `Payer`, `-share` as `Participant`) while excluding `Fruit Total`
- [ ] Dashboard sorts active `Member`s from lowest to highest `Lunch Balance` and updates automatically via PocketBase realtime subscriptions when a `Receipt` is added
- [ ] PocketBase API tests verify zero-sum math, cent rounding (e.g. €10,00 across 3 `Participant`s), fruit exclusion, and invalid input rejection
- [ ] Flutter widget tests verify submitting a `Receipt` and observing updated sorted `Lunch Balance`s
