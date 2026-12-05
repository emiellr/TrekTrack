/// <reference path="../pb_data/types.d.ts" />

routerAdd(
  "POST",
  "/api/trektrack/receipts/{id}/photo",
  (e) => {
    const {
      findReceiptOrThrow,
      assertCanModifyReceipt,
      serializeReceipt,
    } = require(`${__hooks}/lib/receipt_split.js`);

    const receiptId = e.request.pathValue("id");
    const receiptRecord = findReceiptOrThrow(e.app, receiptId);

    assertCanModifyReceipt(receiptRecord, e.auth, {
      isSuperuser: e.hasSuperuserAuth(),
    });

    let files = [];
    try {
      files = e.findUploadedFiles("photo") || [];
    } catch (_) {
      files = [];
    }
    if (files.length === 0 || !files[0]) {
      throw new BadRequestError("Voeg een foto toe om te uploaden.");
    }

    const authId = e.auth && !e.hasSuperuserAuth() ? e.auth.id : "";
    receiptRecord.set("photo", files[0]);
    if (authId) {
      receiptRecord.set("updated_by", authId);
    }
    e.app.save(receiptRecord);

    return e.json(200, {
      receipt: serializeReceipt(receiptRecord),
    });
  },
  $apis.requireAuth()
);

routerAdd(
  "DELETE",
  "/api/trektrack/receipts/{id}/photo",
  (e) => {
    const {
      findReceiptOrThrow,
      assertCanModifyReceipt,
      serializeReceipt,
    } = require(`${__hooks}/lib/receipt_split.js`);

    const receiptId = e.request.pathValue("id");
    const receiptRecord = findReceiptOrThrow(e.app, receiptId);

    assertCanModifyReceipt(receiptRecord, e.auth, {
      isSuperuser: e.hasSuperuserAuth(),
    });

    const authId = e.auth && !e.hasSuperuserAuth() ? e.auth.id : "";
    receiptRecord.set("photo", "");
    if (authId) {
      receiptRecord.set("updated_by", authId);
    }
    e.app.save(receiptRecord);

    return e.json(200, {
      receipt: serializeReceipt(receiptRecord),
    });
  },
  $apis.requireAuth()
);
