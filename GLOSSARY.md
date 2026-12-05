# TrekTrack

TrekTrack is an internal web app for tracking shared daily Albert Heijn lunch runs, maintaining fair rotating payment balances, and separating claimable office fruit expenses.

## Language

### People & Roles

**Member**:
A team member with an account in TrekTrack who can join lunch runs and holds a Lunch Balance.
_Avoid_: User, employee, person

**Admin**:
A Member with privileges to create and archive Members, record Settlements, mark Fruit Reimbursements as reimbursed, and edit locked Receipts.
_Avoid_: Manager, office manager, superuser

**Payer**:
The Member who paid for a specific Receipt at the store.
_Avoid_: Buyer, spender

**Participant**:
A Member who shares in the Lunch Total of a specific Receipt.
_Avoid_: Attendee, eater

**Archived Member**:
A former or inactive Member hidden from new Receipts while preserving historical Receipts, Settlements, and Fruit Reimbursements.
_Avoid_: Deleted user, inactive account

### Receipts & Costs

**Receipt**:
A record of a single grocery purchase with a Payer, a Receipt Total, an optional Fruit Total, a derived Lunch Total, and (when lunch costs apply) Participants.
_Avoid_: Ticket, bill, expense, order

**Receipt Total**:
The full amount paid at the store on a Receipt, equal to the Lunch Total plus any Fruit Total.
_Avoid_: Grand total, grocery total, full total

**Lunch Total**:
The portion of a Receipt spent on lunch (Receipt Total minus Fruit Total), which is credited to the Payer's Lunch Balance and debited across Participants.
_Avoid_: Shared cost, grocery total

**Personal Extra**:
An optional amount within a Receipt's Lunch Total charged exclusively to one Participant rather than split equally.
_Avoid_: Individual item, surcharge, exception

**Shared Pool**:
The portion of a Receipt's Lunch Total remaining after subtracting all Personal Extras, divided equally among all Participants.
_Avoid_: Base lunch, equal split

**Fruit Total**:
The portion of a Receipt spent on office fruit, excluded from Lunch Balances and tracked for reimbursement by the company.
_Avoid_: Office expense, company cost

**Receipt Item**:
An individual product line on a Receipt categorized as lunch, fruit, or other.
_Avoid_: Line item, product, article

### Balances & Reimbursements

**Lunch Balance**:
A Member's cumulative net lunch position (lunch paid minus lunch consumed, plus Settlements); among a day's Participants, the Member with the lowest Lunch Balance is next to pay.
_Avoid_: Total paid, credit, debt, tab

**Settlement**:
A manual balance adjustment outside of a Receipt, used to record opening balances or clear a Member's Lunch Balance.
_Avoid_: Correction, Tikkie, transfer, payout

**Fruit Reimbursement**:
The claimable Fruit Total owed by the company to a Receipt's Payer, tracked with status `open` or `reimbursed`.
_Avoid_: Fruit declaration, expense claim, refund
