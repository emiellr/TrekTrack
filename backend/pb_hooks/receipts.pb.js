/// <reference path="../pb_data/types.d.ts" />

routerAdd(
  "POST",
  "/api/trektrack/receipts",
  (e) => {
    const {
      validateAndPlanReceipt,
      serializeReceipt,
      serializeParticipant,
      serializeItem,
    } = require(`${__hooks}/lib/receipt_split.js`);

    const info = e.requestInfo();
    const body = info.body || {};

    let createdReceipt = null;
    const createdParticipants = [];
    const createdItems = [];

    e.app.runInTransaction((txApp) => {
      const plan = validateAndPlanReceipt(txApp, body, e.auth, {
        isSuperuser: e.hasSuperuserAuth(),
      });

      const receiptsCollection = txApp.findCollectionByNameOrId("receipts");
      const participantsCollection = txApp.findCollectionByNameOrId("receipt_participants");
      const itemsCollection = txApp.findCollectionByNameOrId("receipt_items");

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

      for (const item of plan.items) {
        const itemRecord = new Record(itemsCollection, {
          receipt: receiptRecord.id,
          name: item.name,
          amount_cents: item.amount_cents,
          quantity: item.quantity,
          category: item.category,
          assigned_to: item.assigned_to,
        });
        txApp.save(itemRecord);
        createdItems.push(itemRecord);
      }
    });

    return e.json(201, {
      receipt: serializeReceipt(createdReceipt),
      participants: createdParticipants.map(serializeParticipant),
      items: createdItems.map(serializeItem),
    });
  },
  $apis.requireAuth()
);

routerAdd(
  "PATCH",
  "/api/trektrack/receipts/{id}",
  (e) => {
    const {
      validateAndPlanReceipt,
      serializeReceipt,
      serializeParticipant,
      serializeItem,
    } = require(`${__hooks}/lib/receipt_split.js`);

    const receiptId = e.request.pathValue("id");
    const info = e.requestInfo();
    const body = info.body || {};

    let updatedReceipt = null;
    const updatedParticipants = [];
    const updatedItems = [];

    e.app.runInTransaction((txApp) => {
      let existingReceipt;
      try {
        existingReceipt = txApp.findRecordById("receipts", receiptId);
      } catch (_) {
        throw new NotFoundError("Bonnetje niet gevonden.");
      }
      if (!existingReceipt) {
        throw new NotFoundError("Bonnetje niet gevonden.");
      }

      const isAdmin = Boolean(
        e.hasSuperuserAuth() || (e.auth && e.auth.getString("role") === "admin")
      );
      const currentFruitStatus = existingReceipt.getString("fruit_status");

      if (currentFruitStatus === "reimbursed" && !isAdmin) {
        throw new ForbiddenError(
          "Dit bonnetje is vergrendeld omdat de fruitvergoeding al is vergoed. Alleen een beheerder kan het wijzigen."
        );
      }

      const existingParticipants = txApp.findRecordsByFilter(
        "receipt_participants",
        "receipt = {:receipt}",
        "",
        0,
        0,
        { receipt: existingReceipt.id }
      );
      const existingItems = txApp.findRecordsByFilter(
        "receipt_items",
        "receipt = {:receipt}",
        "",
        0,
        0,
        { receipt: existingReceipt.id }
      );

      const allowedArchivedMemberIds = new Set();
      allowedArchivedMemberIds.add(existingReceipt.getString("payer"));
      for (const p of existingParticipants) {
        allowedArchivedMemberIds.add(p.getString("member"));
      }

      const replaceItems = body.items !== undefined;
      const mergedBody = {
        date: body.date !== undefined ? body.date : existingReceipt.getString("date"),
        payer: body.payer !== undefined ? body.payer : existingReceipt.getString("payer"),
        lunch_cents:
          body.lunch_cents !== undefined
            ? body.lunch_cents
            : existingReceipt.getInt("lunch_cents"),
        fruit_cents:
          body.fruit_cents !== undefined
            ? body.fruit_cents
            : existingReceipt.getInt("fruit_cents"),
        fruit_status:
          body.fruit_status !== undefined ? body.fruit_status : currentFruitStatus,
        note: body.note !== undefined ? body.note : existingReceipt.getString("note"),
        source: body.source !== undefined ? body.source : existingReceipt.getString("source"),
        external_id:
          body.external_id !== undefined
            ? body.external_id
            : existingReceipt.getString("external_id"),
        participants:
          body.participants !== undefined
            ? body.participants
            : existingParticipants.map((p) => ({
                member: p.getString("member"),
                personal_extra_cents: p.getInt("personal_extra_cents"),
              })),
        personal_extras: body.personal_extras,
        items: replaceItems ? body.items : [],
      };

      const plan = validateAndPlanReceipt(txApp, mergedBody, e.auth, {
        isSuperuser: e.hasSuperuserAuth(),
        allowedArchivedMemberIds,
        excludeReceiptId: existingReceipt.id,
      });

      if (plan.fruit_status !== currentFruitStatus && !isAdmin) {
        throw new ForbiddenError("Alleen beheerders kunnen de fruitstatus wijzigen.");
      }

      const authId = e.auth && !e.hasSuperuserAuth() ? e.auth.id : "";

      existingReceipt.set("date", plan.date);
      existingReceipt.set("payer", plan.payer);
      existingReceipt.set("lunch_cents", plan.lunch_cents);
      existingReceipt.set("fruit_cents", plan.fruit_cents);
      existingReceipt.set("fruit_status", plan.fruit_status);
      existingReceipt.set("note", plan.note);
      existingReceipt.set("source", plan.source);
      existingReceipt.set("external_id", plan.external_id);
      if (authId) {
        existingReceipt.set("updated_by", authId);
      }
      txApp.save(existingReceipt);
      updatedReceipt = existingReceipt;

      // Replace receipt_participants atomically
      for (const oldParticipant of existingParticipants) {
        txApp.delete(oldParticipant);
      }

      const participantsCollection = txApp.findCollectionByNameOrId("receipt_participants");
      for (const share of plan.participants) {
        const participantRecord = new Record(participantsCollection, {
          receipt: existingReceipt.id,
          member: share.member,
          personal_extra_cents: share.personal_extra_cents,
          share_cents: share.share_cents,
        });
        txApp.save(participantRecord);
        updatedParticipants.push(participantRecord);
      }

      if (replaceItems) {
        for (const oldItem of existingItems) {
          txApp.delete(oldItem);
        }
        const itemsCollection = txApp.findCollectionByNameOrId("receipt_items");
        for (const item of plan.items) {
          const itemRecord = new Record(itemsCollection, {
            receipt: existingReceipt.id,
            name: item.name,
            amount_cents: item.amount_cents,
            quantity: item.quantity,
            category: item.category,
            assigned_to: item.assigned_to,
          });
          txApp.save(itemRecord);
          updatedItems.push(itemRecord);
        }
      } else {
        for (const existingItem of existingItems) {
          updatedItems.push(existingItem);
        }
      }
    });

    return e.json(200, {
      receipt: serializeReceipt(updatedReceipt),
      participants: updatedParticipants.map(serializeParticipant),
      items: updatedItems.map(serializeItem),
    });
  },
  $apis.requireAuth()
);

routerAdd(
  "DELETE",
  "/api/trektrack/receipts/{id}",
  (e) => {
    const receiptId = e.request.pathValue("id");

    e.app.runInTransaction((txApp) => {
      let existingReceipt;
      try {
        existingReceipt = txApp.findRecordById("receipts", receiptId);
      } catch (_) {
        throw new NotFoundError("Bonnetje niet gevonden.");
      }
      if (!existingReceipt) {
        throw new NotFoundError("Bonnetje niet gevonden.");
      }

      const isAdmin = Boolean(
        e.hasSuperuserAuth() || (e.auth && e.auth.getString("role") === "admin")
      );
      if (existingReceipt.getString("fruit_status") === "reimbursed" && !isAdmin) {
        throw new ForbiddenError(
          "Dit bonnetje is vergrendeld omdat de fruitvergoeding al is vergoed. Alleen een beheerder kan het verwijderen."
        );
      }

      txApp.delete(existingReceipt);
    });

    return e.noContent(204);
  },
  $apis.requireAuth()
);

routerAdd(
  "POST",
  "/api/trektrack/receipts/{id}/photo",
  (e) => {
    const {
      assertCanModifyReceipt,
      serializeReceipt,
    } = require(`${__hooks}/lib/receipt_split.js`);

    const receiptId = e.request.pathValue("id");
    let receiptRecord;
    try {
      receiptRecord = e.app.findRecordById("receipts", receiptId);
    } catch (_) {
      throw new NotFoundError("Bonnetje niet gevonden.");
    }
    if (!receiptRecord) {
      throw new NotFoundError("Bonnetje niet gevonden.");
    }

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
      assertCanModifyReceipt,
      serializeReceipt,
    } = require(`${__hooks}/lib/receipt_split.js`);

    const receiptId = e.request.pathValue("id");
    let receiptRecord;
    try {
      receiptRecord = e.app.findRecordById("receipts", receiptId);
    } catch (_) {
      throw new NotFoundError("Bonnetje niet gevonden.");
    }
    if (!receiptRecord) {
      throw new NotFoundError("Bonnetje niet gevonden.");
    }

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

routerAdd(
  "POST",
  "/api/trektrack/fruit-reimbursements/mark",
  (e) => {
    const { serializeReceipt } = require(`${__hooks}/lib/receipt_split.js`);

    const isAdmin = Boolean(
      e.hasSuperuserAuth() || (e.auth && e.auth.getString("role") === "admin")
    );
    if (!isAdmin) {
      throw new ForbiddenError(
        "Alleen beheerders kunnen de fruitvergoeding-status wijzigen."
      );
    }

    const info = e.requestInfo();
    const body = info.body || {};

    const targetStatus = typeof body.status === "string" ? body.status.trim() : "";
    if (targetStatus !== "open" && targetStatus !== "reimbursed") {
      throw new BadRequestError(
        "Ongeldige fruitstatus. Gebruik 'open' of 'reimbursed'."
      );
    }

    const hasReceiptIds = body.receipt_ids !== undefined;
    const hasMemberOrMonth =
      body.member !== undefined || body.month !== undefined;

    if (hasReceiptIds && hasMemberOrMonth) {
      throw new BadRequestError(
        "Gebruik ofwel receipt_ids ofwel member + month, niet beide tegelijk."
      );
    }
    if (!hasReceiptIds && !hasMemberOrMonth) {
      throw new BadRequestError(
        "Geef receipt_ids of zowel member als month op."
      );
    }

    let uniqueIds = [];
    let memberId = "";
    let startDate = "";
    let endDate = "";

    if (hasReceiptIds) {
      if (!Array.isArray(body.receipt_ids) || body.receipt_ids.length === 0) {
        throw new BadRequestError(
          "Geef minimaal één geldig bonnetje-ID op in receipt_ids."
        );
      }
      const seen = new Set();
      for (const rawId of body.receipt_ids) {
        if (typeof rawId !== "string" || !rawId.trim()) {
          throw new BadRequestError("Elk bonnetje-ID moet een niet-lege tekst zijn.");
        }
        const trimmed = rawId.trim();
        if (!seen.has(trimmed)) {
          seen.add(trimmed);
          uniqueIds.push(trimmed);
        }
      }
    } else {
      memberId = typeof body.member === "string" ? body.member.trim() : "";
      const month = typeof body.month === "string" ? body.month.trim() : "";
      if (!memberId) {
        throw new BadRequestError("Geef een geldig lid-ID op.");
      }
      const monthMatch = /^(\d{4})-(0[1-9]|1[0-2])$/.exec(month);
      if (!monthMatch) {
        throw new BadRequestError("Maand moet het formaat JJJJ-MM hebben.");
      }
      const year = parseInt(monthMatch[1], 10);
      const monthNum = parseInt(monthMatch[2], 10);
      const nextYear = monthNum === 12 ? year + 1 : year;
      const nextMonth = monthNum === 12 ? 1 : monthNum + 1;
      const pad2 = (n) => (n < 10 ? "0" + n : String(n));
      startDate = `${year}-${pad2(monthNum)}-01 00:00:00`;
      endDate = `${nextYear}-${pad2(nextMonth)}-01 00:00:00`;
    }

    const authId = e.auth && !e.hasSuperuserAuth() ? e.auth.id : "";
    const updatedRecords = [];

    e.app.runInTransaction((txApp) => {
      let targets = [];
      if (hasReceiptIds) {
        for (const id of uniqueIds) {
          let rec;
          try {
            rec = txApp.findRecordById("receipts", id);
          } catch (_) {
            throw new NotFoundError("Bonnetje niet gevonden.");
          }
          if (!rec) {
            throw new NotFoundError("Bonnetje niet gevonden.");
          }
          if (rec.getInt("fruit_cents") <= 0) {
            throw new BadRequestError(
              "Dit bonnetje heeft geen fruitbedrag om te markeren."
            );
          }
          targets.push(rec);
        }
      } else {
        targets = txApp.findRecordsByFilter(
          "receipts",
          "payer = {:member} && fruit_cents > 0 && date >= {:start} && date < {:end}",
          "date,created",
          0,
          0,
          { member: memberId, start: startDate, end: endDate }
        );
      }

      for (const rec of targets) {
        if (rec.getString("fruit_status") !== targetStatus) {
          rec.set("fruit_status", targetStatus);
          if (authId) {
            rec.set("updated_by", authId);
          }
          txApp.save(rec);
          updatedRecords.push(rec);
        }
      }
    });

    return e.json(200, {
      status: targetStatus,
      updated_count: updatedRecords.length,
      updated_ids: updatedRecords.map((r) => r.id),
      receipts: updatedRecords.map(serializeReceipt),
    });
  },
  $apis.requireAuth()
);

// Guard direct collection writes on receipts, receipt_participants & receipt_items so invariants
// cannot be bypassed outside the atomic /api/trektrack/receipts endpoint.
onRecordCreateRequest((e) => {
  if (!e.hasSuperuserAuth()) {
    throw new ForbiddenError("Gebruik POST /api/trektrack/receipts om bonnetjes aan te maken.");
  }
  e.next();
}, "receipts", "receipt_participants", "receipt_items");

onRecordUpdateRequest((e) => {
  if (!e.hasSuperuserAuth()) {
    throw new ForbiddenError("Direct bewerken van deze collectie is niet toegestaan.");
  }
  e.next();
}, "receipts", "receipt_participants", "receipt_items");

onRecordDeleteRequest((e) => {
  if (!e.hasSuperuserAuth()) {
    throw new ForbiddenError("Direct verwijderen uit deze collectie is niet toegestaan.");
  }
  e.next();
}, "receipts", "receipt_participants", "receipt_items");
