---
status: accepted
---

# Line-Item-Ready Receipt Schema for Manual v1 Entry

Although v1 focuses on fast manual entry using a Receipt Total and Fruit Total, the database schema already includes a `receipt_items` collection alongside `source` (`manual` | `ocr` | `ah_api`) and `external_id` fields on `receipts`. This avoids a breaking schema migration when OCR receipt scanning and Albert Heijn API imports are added later.
