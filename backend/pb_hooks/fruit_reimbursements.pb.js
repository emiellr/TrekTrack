/// <reference path="../pb_data/types.d.ts" />

routerAdd(
  "POST",
  "/api/trektrack/fruit-reimbursements/mark",
  (e) => {
    const {
      isAdminAuth,
      findReceiptOrThrow,
      serializeReceipt,
    } = require(`${__hooks}/lib/receipt_split.js`);
    const { parseMonthKey } = require(`${__hooks}/lib/month_key.js`);

    if (!isAdminAuth(e.auth, { isSuperuser: e.hasSuperuserAuth() })) {
      throw new ForbiddenError(
        "Alleen beheerders kunnen de fruitvergoeding-status wijzigen."
      );
    }

    const info = e.requestInfo();
    const body = info.body || {};

    const targetStatus =
      typeof body.status === "string" ? body.status.trim() : "";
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
          throw new BadRequestError(
            "Elk bonnetje-ID moet een niet-lege tekst zijn."
          );
        }
        const trimmed = rawId.trim();
        if (!seen.has(trimmed)) {
          seen.add(trimmed);
          uniqueIds.push(trimmed);
        }
      }
    } else {
      memberId = typeof body.member === "string" ? body.member.trim() : "";
      if (!memberId) {
        throw new BadRequestError("Geef een geldig lid-ID op.");
      }
      const parsedMonth = parseMonthKey(body.month);
      startDate = parsedMonth.startDate;
      endDate = parsedMonth.endDate;
    }

    const authId = e.auth && !e.hasSuperuserAuth() ? e.auth.id : "";
    const updatedRecords = [];

    e.app.runInTransaction((txApp) => {
      let targets = [];
      if (hasReceiptIds) {
        for (const id of uniqueIds) {
          const rec = findReceiptOrThrow(txApp, id);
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
