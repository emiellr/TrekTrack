/// <reference path="../../pb_data/types.d.ts" />

const VALID_SOURCES = ["manual", "ocr", "ah_api"];
const VALID_FRUIT_STATUSES = ["open", "reimbursed"];

function assertNonNegativeInt(value, fieldName) {
  if (typeof value !== "number" || !Number.isInteger(value) || value < 0) {
    throw new BadRequestError(`${fieldName} moet een geheel getal groter of gelijk aan 0 zijn.`);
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

function assertActiveMember(app, memberId, roleLabel) {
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
  if (userRecord.getBool("archived")) {
    throw new BadRequestError(`${roleLabel} is gearchiveerd en kan niet worden gebruikt.`);
  }
  return userRecord;
}

function validateAndPlanReceipt(app, body, authRecord, options) {
  const opts = options || {};
  const isAdmin = Boolean(opts.isSuperuser || (authRecord && authRecord.getString("role") === "admin"));

  const rawDate = typeof body.date === "string" ? body.date.trim() : "";
  if (!rawDate) {
    throw new BadRequestError("Datum is verplicht.");
  }

  const payerId = typeof body.payer === "string" ? body.payer.trim() : "";
  assertActiveMember(app, payerId, "Betaler");

  const lunchCents = assertNonNegativeInt(
    body.lunch_cents === undefined ? 0 : body.lunch_cents,
    "lunch_cents"
  );
  const fruitCents = assertNonNegativeInt(
    body.fruit_cents === undefined ? 0 : body.fruit_cents,
    "fruit_cents"
  );

  if (lunchCents === 0 && fruitCents === 0) {
    throw new BadRequestError("Vul een lunchbedrag of fruitbedrag groter dan € 0,00 in.");
  }

  const normalizedParticipants = normalizeParticipants(body.participants);
  for (const p of normalizedParticipants) {
    assertActiveMember(app, p.member, "Deelnemer");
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

  return {
    date: rawDate,
    payer: payerId,
    lunch_cents: lunchCents,
    fruit_cents: fruitCents,
    fruit_status: fruitStatus,
    note: note,
    source: source,
    external_id: externalId,
    participants: shares,
  };
}

function assertCanModifyReceipt(receiptRecord, authRecord, options) {
  const opts = options || {};
  const isAdmin = Boolean(
    opts.isSuperuser || (authRecord && authRecord.getString("role") === "admin")
  );
  if (receiptRecord.getString("fruit_status") === "reimbursed" && !isAdmin) {
    throw new ForbiddenError(
      "Dit bonnetje is al vergoed en kan alleen door een beheerder worden gewijzigd."
    );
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
    lunch_cents: record.getInt("lunch_cents"),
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

module.exports = {
  assertNonNegativeInt,
  normalizeParticipants,
  calculateLunchShares,
  assertActiveMember,
  validateAndPlanReceipt,
  assertCanModifyReceipt,
  receiptPhotoUrl,
  serializeReceipt,
  serializeParticipant,
};
