/// <reference path="../pb_data/types.d.ts" />

onRecordCreateRequest((e) => {
  if (!e.hasSuperuserAuth() && e.auth?.getString("role") !== "admin") {
    throw new ForbiddenError("Alleen beheerders kunnen verrekeningen aanmaken.");
  }

  const body = e.requestInfo().body || {};
  if (body.amount_cents === undefined) {
    throw new BadRequestError("Bedrag is verplicht en moet ongelijk aan € 0,00 zijn.");
  }
  if (
    typeof body.amount_cents !== "number" ||
    !Number.isInteger(body.amount_cents) ||
    body.amount_cents === 0
  ) {
    throw new BadRequestError("Bedrag moet een geheel aantal centen ongelijk aan 0 zijn.");
  }

  const recordAmount = e.record.getFloat("amount_cents");
  if (!Number.isInteger(recordAmount) || recordAmount === 0) {
    throw new BadRequestError("Bedrag moet een geheel aantal centen ongelijk aan 0 zijn.");
  }

  if (e.auth && !e.hasSuperuserAuth()) {
    e.record.set("created_by", e.auth.id);
  }

  e.next();
}, "settlements");

onRecordUpdateRequest((e) => {
  if (!e.hasSuperuserAuth() && e.auth?.getString("role") !== "admin") {
    throw new ForbiddenError("Alleen beheerders kunnen verrekeningen wijzigen.");
  }

  const body = e.requestInfo().body || {};
  if (body.amount_cents !== undefined) {
    if (
      typeof body.amount_cents !== "number" ||
      !Number.isInteger(body.amount_cents) ||
      body.amount_cents === 0
    ) {
      throw new BadRequestError("Bedrag moet een geheel aantal centen ongelijk aan 0 zijn.");
    }
  }

  const recordAmount = e.record.getFloat("amount_cents");
  if (!Number.isInteger(recordAmount) || recordAmount === 0) {
    throw new BadRequestError("Bedrag moet een geheel aantal centen ongelijk aan 0 zijn.");
  }

  const original = e.record.original();
  e.record.set("created_by", original.getString("created_by"));

  e.next();
}, "settlements");

onRecordDeleteRequest((e) => {
  if (!e.hasSuperuserAuth() && e.auth?.getString("role") !== "admin") {
    throw new ForbiddenError("Alleen beheerders kunnen verrekeningen verwijderen.");
  }
  e.next();
}, "settlements");
