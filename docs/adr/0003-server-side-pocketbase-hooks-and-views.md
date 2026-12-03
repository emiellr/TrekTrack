---
status: accepted
---

# Server-Side PocketBase Migrations, Hooks, and SQL Views

Rather than computing balances client-side with API rules alone, we manage the schema via version-controlled `pb_migrations`, enforce domain invariants in `pb_hooks` (integer-cent math, zero-sum splits, Personal Extras ≤ Lunch Total, and reimbursement locks), and expose read models (`member_balances`, monthly fruit summaries) via PocketBase SQL Views. This keeps balances consistent across all clients and protects future write paths such as OCR and Albert Heijn API imports.
