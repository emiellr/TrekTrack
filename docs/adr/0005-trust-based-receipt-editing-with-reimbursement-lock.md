---
status: accepted
---

# Trust-Based Receipt Editing with Reimbursement Lock

Any authenticated Member may create Receipts (including on behalf of another Payer) and edit or delete any Receipt as long as its Fruit Reimbursement status is still `open`, with `created_by` and `updated_by` recorded for transparency. Once an Admin marks a Receipt's Fruit Reimbursement as `reimbursed`, only an Admin can modify or delete it; this balances low friction for a small internal team with accounting integrity for the company.
