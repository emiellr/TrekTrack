/// <reference path="../pb_data/types.d.ts" />

// Guard direct collection writes on receipts, receipt_participants & receipt_items so invariants
// cannot be bypassed outside the atomic /api/trektrack/receipts endpoint.
onRecordCreateRequest((e) => {
  if (!e.hasSuperuserAuth()) {
    throw new ForbiddenError(
      "Gebruik POST /api/trektrack/receipts om bonnetjes aan te maken."
    );
  }
  e.next();
}, "receipts", "receipt_participants", "receipt_items");

onRecordUpdateRequest((e) => {
  if (!e.hasSuperuserAuth()) {
    throw new ForbiddenError(
      "Direct bewerken van deze collectie is niet toegestaan."
    );
  }
  e.next();
}, "receipts", "receipt_participants", "receipt_items");

onRecordDeleteRequest((e) => {
  if (!e.hasSuperuserAuth()) {
    throw new ForbiddenError(
      "Direct verwijderen uit deze collectie is niet toegestaan."
    );
  }
  e.next();
}, "receipts", "receipt_participants", "receipt_items");
