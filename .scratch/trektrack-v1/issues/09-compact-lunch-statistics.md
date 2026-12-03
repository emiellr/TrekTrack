# 09: Compact Lunch Statistics

**What to build:** Display compact, glanceable statistics in the app showing each `Member`'s number of times paid as `Payer` (for lunch `Receipt`s) and the average lunch cost per `Participant`, computed cleanly from `Receipt`s while excluding `Settlement`s and fruit-only `Receipt`s and handling `Archived Member`s cleanly.

**Blocked by:** 02: Equal-Split Receipt Entry and Live Lunch Balance, 08: Admin Member Management, Archiving, and Settlements

**Status:** ready-for-agent

- [ ] Backend SQL View or query exposes per-`Member` times paid as lunch `Payer` and overall/per-run average lunch cost per `Participant`
- [ ] Statistics exclude `Settlement`s and fruit-only `Receipt`s (`Lunch Total` = €0) from lunch averages and payment counts
- [ ] Dashboard or dedicated compact stats card renders times paid and average lunch cost p.p. in Dutch currency formatting, updating when new `Receipt`s are added
- [ ] PocketBase API tests verify stats accuracy across mixed lunch `Receipt`s, fruit-only `Receipt`s, `Settlement`s, and `Archived Member`s
- [ ] Flutter widget tests verify rendering of the compact statistics section
