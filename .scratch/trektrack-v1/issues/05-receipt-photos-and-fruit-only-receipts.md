# 05: Receipt Photos and Fruit-Only Receipts

**What to build:** Allow attaching an optional receipt photo (camera or gallery picker on mobile, file picker on desktop) when creating or editing a `Receipt`, stored in PocketBase and viewable in receipt details. When `Fruit Total` > €0 and no photo is attached, show a non-blocking friendly reminder. Also support fruit-only `Receipt`s (€0 `Lunch Total`, >€0 `Fruit Total`, no `Participant`s required).

**Blocked by:** 02: Equal-Split Receipt Entry and Live Lunch Balance

**Status:** ready-for-agent

- [ ] `Receipt` form supports uploading, previewing, replacing, and removing an optional receipt photo stored via PocketBase file storage
- [ ] Submitting or editing a `Receipt` with `Fruit Total` > €0 and no photo displays a non-blocking Dutch reminder encouraging a photo for reimbursement
- [ ] A fruit-only `Receipt` (`Lunch Total` = €0, `Fruit Total` > €0, zero `Participant`s) is accepted by both UI and server-side `pb_hooks` without affecting any `Lunch Balance`
- [ ] A `Receipt` with both `Lunch Total` = €0 and `Fruit Total` = €0 is rejected server-side
- [ ] PocketBase API tests verify photo upload/retrieval, fruit-only `Receipt` creation, and zero-total rejection
- [ ] Flutter widget tests verify the fruit-without-photo reminder and fruit-only `Receipt` submission
