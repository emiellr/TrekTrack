# 03: Dashboard "Wie gaat er mee?" Payer Selector

**What to build:** On the dashboard, a `Member` can tap which active `Member`s are joining today's Albert Heijn run in an interactive *"Wie gaat er mee?"* selector. The UI immediately highlights which selected `Participant` has the lowest `Lunch Balance` (and is therefore next to pay) and provides a 1-click *"Bonnetje invullen"* button that opens the `Receipt` form with those `Participant`s and the suggested `Payer` pre-filled.

**Blocked by:** 02: Equal-Split Receipt Entry and Live Lunch Balance

**Status:** ready-for-agent

- [ ] Dashboard includes an interactive *"Wie gaat er mee?"* toggle list of active `Member`s (with quick select-all / clear controls)
- [ ] Whenever one or more `Member`s are selected, the dashboard prominently highlights the selected `Member` with the lowest `Lunch Balance` as the suggested `Payer` (with deterministic tie-breaking)
- [ ] Clicking *"Bonnetje invullen"* navigates to the `Receipt` form with the selected `Participant`s and suggested `Payer` pre-populated, while still allowing manual overrides before saving
- [ ] Flutter widget tests verify toggling `Participant`s updates the highlighted `Payer` and pre-fills the `Receipt` form accurately
