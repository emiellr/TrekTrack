/// <reference path="../../pb_data/types.d.ts" />

const VALID_SOURCES = ["manual", "ocr", "ah_api"];
const VALID_FRUIT_STATUSES = ["open", "reimbursed"];
const VALID_ITEM_CATEGORIES = ["lunch", "fruit", "other"];
const RECEIPT_LOCKED_MESSAGE =
  "Dit bonnetje is vergrendeld omdat de fruitvergoeding al is vergoed. Alleen een beheerder kan het wijzigen.";

function isAdminAuth(authRecord, options) {
  const opts = options || {};
  return Boolean(
    opts.isSuperuser || (authRecord && authRecord.getString("role") === "admin")
  );
}

function assertNonNegativeInt(value, fieldName) {
  if (typeof value !== "number" || !Number.isInteger(value) || value < 0) {
    throw new BadRequestError(`${fieldName} moet een geheel getal groter of gelijk aan 0 zijn.`);
  }
  return value;
}

function assertPositiveInt(value, fieldName) {
  if (typeof value !== "number" || !Number.isInteger(value) || value <= 0) {
    throw new BadRequestError(`${fieldName} moet een geheel getal groter dan 0 zijn.`);
  }
  return value;
}

function normalizeParticipants(rawParticipants) {
  if (rawParticipants === undefined || rawParticipants === null) {
    return [];
  }
  if (!Array.isArray(rawParticipants)) {
    throw new BadRequestError("participants moet een lijst zijn.");
  }

  const seen = new Set();
  const normalized = [];

  for (const entry of rawParticipants) {
    let memberId;
    let personalExtraCents = 0;

    if (typeof entry === "string") {
      memberId = entry.trim();
    } else if (entry && typeof entry === "object") {
      memberId = typeof entry.member === "string" ? entry.member.trim() : "";
      if (entry.personal_extra_cents !== undefined && entry.personal_extra_cents !== null) {
        personalExtraCents = assertNonNegativeInt(
          entry.personal_extra_cents,
          "personal_extra_cents"
        );
      }
    } else {
      throw new BadRequestError("Ongeldige deelnemer in participants.");
    }

    if (!memberId) {
      throw new BadRequestError("Elke deelnemer moet een geldig lid-ID hebben.");
    }
    if (seen.has(memberId)) {
      throw new BadRequestError("Dezelfde deelnemer mag niet dubbel worden opgegeven.");
    }
    seen.add(memberId);
    normalized.push({
      member: memberId,
      personal_extra_cents: personalExtraCents,
    });
  }

  return normalized;
}

function applyPersonalExtras(normalizedParticipants, rawPersonalExtras) {
  if (rawPersonalExtras === undefined || rawPersonalExtras === null) {
    return normalizedParticipants;
  }

  const byMember = new Map();
  for (const p of normalizedParticipants) {
    byMember.set(p.member, p);
  }

  const entries = [];
  if (Array.isArray(rawPersonalExtras)) {
    for (const item of rawPersonalExtras) {
      if (!item || typeof item !== "object") {
        throw new BadRequestError("Ongeldige persoonlijke extra in personal_extras.");
      }
      const memberId = typeof item.member === "string" ? item.member.trim() : "";
      const rawAmount =
        item.personal_extra_cents !== undefined ? item.personal_extra_cents : item.amount_cents;
      entries.push([memberId, rawAmount]);
    }
  } else if (typeof rawPersonalExtras === "object") {
    for (const key of Object.keys(rawPersonalExtras)) {
      entries.push([key.trim(), rawPersonalExtras[key]]);
    }
  } else {
    throw new BadRequestError("personal_extras moet een object of lijst zijn.");
  }

  const seenInMap = new Set();
  for (const [memberId, rawAmount] of entries) {
    if (!memberId) {
      throw new BadRequestError("Elke persoonlijke extra moet een geldig lid-ID hebben.");
    }
    const amount = assertNonNegativeInt(rawAmount, "personal_extra_cents");
    if (seenInMap.has(memberId)) {
      throw new BadRequestError("Persoonlijke extra mag niet dubbel worden opgegeven.");
    }
    seenInMap.add(memberId);

    const participant = byMember.get(memberId);
    if (!participant) {
      throw new BadRequestError(
        "Een persoonlijke extra kan alleen worden toegewezen aan een deelnemer."
      );
    }
    if (participant.personal_extra_cents > 0 && amount > 0) {
      throw new BadRequestError(
        "Persoonlijke extra voor dezelfde deelnemer mag maar één keer worden opgegeven."
      );
    }
    if (amount > 0) {
      participant.personal_extra_cents = amount;
    }
  }

  return normalizedParticipants;
}

function calculateLunchShares(lunchCents, normalizedParticipants) {
  assertNonNegativeInt(lunchCents, "lunch_cents");

  if (lunchCents > 0 && normalizedParticipants.length === 0) {
    throw new BadRequestError("Selecteer minimaal één deelnemer bij een lunchbedrag groter dan € 0,00.");
  }

  if (normalizedParticipants.length === 0) {
    return [];
  }

  // Deterministic ordering by member ID ascending (code-unit order).
  const sorted = normalizedParticipants.slice().sort((a, b) => {
    if (a.member < b.member) return -1;
    if (a.member > b.member) return 1;
    return 0;
  });

  let totalPersonalExtras = 0;
  for (const p of sorted) {
    totalPersonalExtras += assertNonNegativeInt(p.personal_extra_cents, "personal_extra_cents");
  }

  if (totalPersonalExtras > lunchCents) {
    throw new BadRequestError(
      "Persoonlijke extra's mogen samen niet hoger zijn dan het lunchbedrag."
    );
  }

  if (lunchCents === 0) {
    return [];
  }

  const sharedPool = lunchCents - totalPersonalExtras;
  const count = sorted.length;
  const baseShare = Math.floor(sharedPool / count);
  const remainder = sharedPool % count;

  return sorted.map((p, index) => ({
    member: p.member,
    personal_extra_cents: p.personal_extra_cents,
    share_cents: baseShare + (index < remainder ? 1 : 0) + p.personal_extra_cents,
  }));
}

function assertActiveMember(app, memberId, roleLabel, allowedArchivedIds) {
  if (typeof memberId !== "string" || !memberId.trim()) {
    throw new BadRequestError(`${roleLabel} is verplicht.`);
  }
  let userRecord;
  try {
    userRecord = app.findRecordById("users", memberId.trim());
  } catch (_) {
    throw new BadRequestError(`${roleLabel} bestaat niet.`);
  }
  if (!userRecord) {
    throw new BadRequestError(`${roleLabel} bestaat niet.`);
  }
  if (
    userRecord.getBool("archived") &&
    (!allowedArchivedIds || !allowedArchivedIds.has(userRecord.id))
  ) {
    throw new BadRequestError(`${roleLabel} is gearchiveerd en kan niet worden gebruikt.`);
  }
  return userRecord;
}

function normalizeAndValidateItems(app, rawItems) {
  if (rawItems === undefined || rawItems === null) {
    return [];
  }
  if (!Array.isArray(rawItems)) {
    throw new BadRequestError("items moet een lijst zijn.");
  }

  const normalized = [];
  for (const entry of rawItems) {
    if (!entry || typeof entry !== "object") {
      throw new BadRequestError("Elk artikel in items moet een object zijn.");
    }

    const name = typeof entry.name === "string" ? entry.name.trim() : "";
    if (!name) {
      throw new BadRequestError("Elk artikel moet een naam hebben.");
    }

    const amountCents = assertNonNegativeInt(entry.amount_cents, "amount_cents");

    const rawQuantity =
      entry.quantity === undefined || entry.quantity === null ? 1 : entry.quantity;
    if (typeof rawQuantity !== "number" || !Number.isInteger(rawQuantity) || rawQuantity < 1) {
      throw new BadRequestError("quantity moet een geheel getal groter of gelijk aan 1 zijn.");
    }

    const category = typeof entry.category === "string" ? entry.category.trim() : "";
    if (VALID_ITEM_CATEGORIES.indexOf(category) === -1) {
      throw new BadRequestError("Categorie van artikel moet 'lunch', 'fruit' of 'other' zijn.");
    }

    const assignedTo =
      entry.assigned_to === undefined || entry.assigned_to === null
        ? ""
        : String(entry.assigned_to).trim();
    if (assignedTo !== "") {
      assertActiveMember(app, assignedTo, "Toegewezen lid");
    }

    normalized.push({
      name: name,
      amount_cents: amountCents,
      quantity: rawQuantity,
      category: category,
      assigned_to: assignedTo,
    });
  }

  return normalized;
}

function validateAndPlanReceipt(app, body, authRecord, options) {
  const opts = options || {};
  const isAdmin = isAdminAuth(authRecord, opts);
  const allowedArchivedIds = opts.allowedArchivedMemberIds || null;

  if (Object.prototype.hasOwnProperty.call(body, "lunch_cents")) {
    throw new BadRequestError(
      "Het veld lunch_cents wordt niet meer ondersteund; gebruik total_cents en fruit_cents."
    );
  }

  const rawDate = typeof body.date === "string" ? body.date.trim() : "";
  if (!rawDate) {
    throw new BadRequestError("Datum is verplicht.");
  }

  const payerId = typeof body.payer === "string" ? body.payer.trim() : "";
  assertActiveMember(app, payerId, "Betaler", allowedArchivedIds);

  const totalCents = assertPositiveInt(body.total_cents, "total_cents");
  const fruitCents = assertNonNegativeInt(
    body.fruit_cents === undefined ? 0 : body.fruit_cents,
    "fruit_cents"
  );
  if (fruitCents > totalCents) {
    throw new BadRequestError("Het fruitbedrag mag niet hoger zijn dan het totaalbedrag.");
  }
  const lunchCents = totalCents - fruitCents;

  const normalizedParticipants = applyPersonalExtras(
    normalizeParticipants(body.participants),
    body.personal_extras
  );
  for (const p of normalizedParticipants) {
    assertActiveMember(app, p.member, "Deelnemer", allowedArchivedIds);
  }

  const shares = calculateLunchShares(lunchCents, normalizedParticipants);

  const source = body.source === undefined || body.source === "" ? "manual" : body.source;
  if (typeof source !== "string" || VALID_SOURCES.indexOf(source) === -1) {
    throw new BadRequestError("Ongeldige bron (source).");
  }

  const fruitStatus =
    body.fruit_status === undefined || body.fruit_status === "" ? "open" : body.fruit_status;
  if (typeof fruitStatus !== "string" || VALID_FRUIT_STATUSES.indexOf(fruitStatus) === -1) {
    throw new BadRequestError("Ongeldige fruitstatus.");
  }
  if (fruitStatus === "reimbursed" && !isAdmin) {
    throw new ForbiddenError("Alleen beheerders kunnen de fruitstatus op 'reimbursed' zetten.");
  }

  const note = body.note === undefined || body.note === null ? "" : String(body.note);
  const externalId =
    body.external_id === undefined || body.external_id === null ? "" : String(body.external_id).trim();

  if (externalId !== "") {
    let existing = null;
    try {
      existing = app.findFirstRecordByData("receipts", "external_id", externalId);
    } catch (_) {
      existing = null;
    }
    if (existing && existing.id !== opts.excludeReceiptId) {
      throw new BadRequestError("Er bestaat al een bonnetje met dit external_id.");
    }
  }

  const items = normalizeAndValidateItems(app, body.items);

  return {
    date: rawDate,
    payer: payerId,
    total_cents: totalCents,
    fruit_cents: fruitCents,
    fruit_status: fruitStatus,
    note: note,
    source: source,
    external_id: externalId,
    participants: shares,
    items: items,
  };
}

function findReceiptOrThrow(app, receiptId) {
  let receiptRecord;
  try {
    receiptRecord = app.findRecordById("receipts", receiptId);
  } catch (_) {
    throw new NotFoundError("Bonnetje niet gevonden.");
  }
  if (!receiptRecord) {
    throw new NotFoundError("Bonnetje niet gevonden.");
  }
  return receiptRecord;
}

function assertCanModifyReceipt(receiptRecord, authRecord, options) {
  if (
    receiptRecord.getString("fruit_status") === "reimbursed" &&
    !isAdminAuth(authRecord, options)
  ) {
    throw new ForbiddenError(RECEIPT_LOCKED_MESSAGE);
  }
}

function receiptPhotoUrl(record) {
  const filename = record.getString("photo");
  if (!filename) {
    return "";
  }
  return `/api/files/receipts/${record.id}/${encodeURIComponent(filename)}`;
}

function serializeReceipt(record) {
  const photo = record.getString("photo");
  return {
    id: record.id,
    date: record.getString("date"),
    payer: record.getString("payer"),
    total_cents: record.getInt("total_cents"),
    fruit_cents: record.getInt("fruit_cents"),
    fruit_status: record.getString("fruit_status"),
    photo: photo,
    photo_url: receiptPhotoUrl(record),
    note: record.getString("note"),
    source: record.getString("source"),
    external_id: record.getString("external_id"),
    created_by: record.getString("created_by"),
    updated_by: record.getString("updated_by"),
    created: record.getString("created"),
    updated: record.getString("updated"),
  };
}

function serializeParticipant(record) {
  return {
    id: record.id,
    receipt: record.getString("receipt"),
    member: record.getString("member"),
    personal_extra_cents: record.getInt("personal_extra_cents"),
    share_cents: record.getInt("share_cents"),
  };
}

function serializeItem(record) {
  return {
    id: record.id,
    receipt: record.getString("receipt"),
    name: record.getString("name"),
    amount_cents: record.getInt("amount_cents"),
    quantity: record.getInt("quantity"),
    category: record.getString("category"),
    assigned_to: record.getString("assigned_to"),
  };
}

module.exports = {
  isAdminAuth,
  assertNonNegativeInt,
  assertPositiveInt,
  normalizeParticipants,
  applyPersonalExtras,
  calculateLunchShares,
  assertActiveMember,
  normalizeAndValidateItems,
  validateAndPlanReceipt,
  findReceiptOrThrow,
  assertCanModifyReceipt,
  receiptPhotoUrl,
  serializeReceipt,
  serializeParticipant,
  serializeItem,
};
