/// <reference path="../pb_data/types.d.ts" />

routerAdd(
  "POST",
  "/api/trektrack/receipts",
  (e) => {
    const {
      validateAndPlanReceipt,
      serializeReceipt,
      serializeParticipant,
    } = require(`${__hooks}/lib/receipt_split.js`);

    const info = e.requestInfo();
    const body = info.body || {};

    let createdReceipt = null;
    const createdParticipants = [];

    e.app.runInTransaction((txApp) => {
      const plan = validateAndPlanReceipt(txApp, body, e.auth, {
        isSuperuser: e.hasSuperuserAuth(),
      });

      const receiptsCollection = txApp.findCollectionByNameOrId("receipts");
      const participantsCollection = txApp.findCollectionByNameOrId("receipt_participants");

      const authId = e.auth && !e.hasSuperuserAuth() ? e.auth.id : "";

      const receiptRecord = new Record(receiptsCollection, {
        date: plan.date,
        payer: plan.payer,
        lunch_cents: plan.lunch_cents,
        fruit_cents: plan.fruit_cents,
        fruit_status: plan.fruit_status,
        note: plan.note,
        source: plan.source,
        external_id: plan.external_id,
        created_by: authId,
        updated_by: authId,
      });
      txApp.save(receiptRecord);
      createdReceipt = receiptRecord;

      for (const share of plan.participants) {
        const participantRecord = new Record(participantsCollection, {
          receipt: receiptRecord.id,
          member: share.member,
          personal_extra_cents: share.personal_extra_cents,
          share_cents: share.share_cents,
        });
        txApp.save(participantRecord);
        createdParticipants.push(participantRecord);
      }
    });

    return e.json(201, {
      receipt: serializeReceipt(createdReceipt),
      participants: createdParticipants.map(serializeParticipant),
    });
  },
  $apis.requireAuth()
);

// Guard direct collection writes on receipts & receipt_participants so invariants
// cannot be bypassed outside the atomic /api/trektrack/receipts endpoint.
onRecordCreateRequest((e) => {
  if (!e.hasSuperuserAuth()) {
    throw new ForbiddenError("Gebruik POST /api/trektrack/receipts om bonnetjes aan te maken.");
  }
  e.next();
}, "receipts", "receipt_participants");

onRecordUpdateRequest((e) => {
  if (!e.hasSuperuserAuth()) {
    throw new ForbiddenError("Direct bewerken van deze collectie is niet toegestaan.");
  }
  e.next();
}, "receipts", "receipt_participants");

onRecordDeleteRequest((e) => {
  if (!e.hasSuperuserAuth()) {
    throw new ForbiddenError("Direct verwijderen uit deze collectie is niet toegestaan.");
  }
  e.next();
}, "receipts", "receipt_participants");
