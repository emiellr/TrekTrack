# 04: Personal Extras and Line-Item-Ready Receipt Schema

**What to build:** Extend `Receipt` entry and server-side validation so any `Participant` can have an optional `Personal Extra` (subtracted from the `Shared Pool` and charged directly to that `Participant`), with a live per-`Participant` share breakdown shown before saving. Prepare the schema for future OCR and Albert Heijn API imports by adding `Receipt Item` support (`lunch` | `fruit` | `other`), `source` (`manual` | `ocr` | `ah_api`), and unique-when-set `external_id` on `Receipt`s, with optional manual `Receipt Item` entry in the form.

**Blocked by:** 02: Equal-Split Receipt Entry and Live Lunch Balance

**Status:** ready-for-agent

- [ ] `Receipt` form allows entering an optional `Personal Extra` per `Participant` and shows a live preview of the `Shared Pool` share plus each `Participant`'s exact total
- [ ] Server-side `pb_hooks` reject `Personal Extra`s that are negative, assigned to non-`Participant`s, or sum to more than `Lunch Total`, while preserving the zero-sum `Lunch Balance` invariant
- [ ] Schema includes `Receipt Item` records (name, amount in cents, quantity, category `lunch`/`fruit`/`other`, optional assigned `Member`) plus `source` and unique-when-set `external_id` on `Receipt`s per ADR-0004
- [ ] Users can optionally add `Receipt Item` lines in the manual `Receipt` form without slowing down quick total-only entry
- [ ] PocketBase API tests verify `Personal Extra` math, invalid-extra rejection, `Receipt Item` persistence, and `external_id` uniqueness
- [ ] Flutter widget tests verify live split preview with `Personal Extra`s and optional `Receipt Item` entry
