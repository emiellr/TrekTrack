import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

describe("Receipt editing, deletion, audit fields, and reimbursement lock", () => {
  let pb: TestPocketBase;
  let anna: any;
  let bram: any;
  let clara: any;
  let archivedMember: any;
  let annaToken: string;
  let bramToken: string;
  let claraToken: string;

  beforeAll(async () => {
    pb = await startTestPocketBase();
    anna = await pb.seedMember({
      email: "anna@example.com",
      password: "Password123!",
      name: "Anna Admin",
      role: "admin",
    });
    bram = await pb.seedMember({
      email: "bram@example.com",
      password: "Password123!",
      name: "Bram Bakker",
      role: "member",
    });
    clara = await pb.seedMember({
      email: "clara@example.com",
      password: "Password123!",
      name: "Clara Copier",
      role: "member",
    });
    archivedMember = await pb.seedMember({
      email: "oud@example.com",
      password: "Password123!",
      name: "Oud Collega",
      role: "member",
      archived: true,
    });

    annaToken = (await pb.authMember("anna@example.com", "Password123!")).token;
    bramToken = (await pb.authMember("bram@example.com", "Password123!")).token;
    claraToken = (await pb.authMember("clara@example.com", "Password123!")).token;
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("any member can edit an open receipt, recalculating shares and member_balances while preserving created_by and updating updated_by", async () => {
    // Bram creates a €15,00 total (€3,00 fruit -> €12,00 derived lunch) receipt paid by Anna for Anna, Bram, Clara (€4,00 each)
    const createRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 1500,
        fruit_cents: 300,
        note: "Originele notitie",
        participants: [anna.id, bram.id, clara.id],
      },
    });
    expect(createRes.status).toBe(201);
    const receiptId = createRes.data.receipt.id;
    expect(createRes.data.receipt.created_by).toBe(bram.id);
    expect(createRes.data.receipt.updated_by).toBe(bram.id);

    // Clara (another non-admin Member) edits the open receipt:
    // Payer changes to Bram, total becomes €14,50 with €4,50 fruit (-> €10,00 derived lunch) for Bram and Clara (€5,00 each)
    const patchRes = await pb.api(`/api/trektrack/receipts/${receiptId}`, {
      method: "PATCH",
      token: claraToken,
      body: {
        date: "2026-12-04",
        payer: bram.id,
        total_cents: 1450,
        fruit_cents: 450,
        note: "Aangepaste notitie",
        participants: [bram.id, clara.id],
      },
    });

    expect(patchRes.status).toBe(200);
    expect(patchRes.data.receipt.id).toBe(receiptId);
    expect(patchRes.data.receipt.date.startsWith("2026-12-04")).toBe(true);
    expect(patchRes.data.receipt.payer).toBe(bram.id);
    expect(patchRes.data.receipt.total_cents).toBe(1450);
    expect(patchRes.data.receipt.lunch_cents).toBeUndefined();
    expect(patchRes.data.receipt.fruit_cents).toBe(450);
    expect(patchRes.data.receipt.fruit_status).toBe("open");
    expect(patchRes.data.receipt.note).toBe("Aangepaste notitie");
    // Audit fields: created_by preserved (Bram), updated_by updated (Clara)
    expect(patchRes.data.receipt.created_by).toBe(bram.id);
    expect(patchRes.data.receipt.updated_by).toBe(clara.id);

    expect(patchRes.data.participants).toHaveLength(2);
    expect(patchRes.data.participants.map((p: any) => p.share_cents)).toEqual([500, 500]);

    // Verify member_balances recalculated atomically:
    // Anna: 0 (no longer payer or participant)
    // Bram: +1000 - 500 = +500
    // Clara: 0 - 500 = -500
    const balancesRes = await pb.api(
      "/api/collections/member_balances/records?filter=(archived=false)&sort=balance_cents,name",
      { token: annaToken }
    );
    expect(balancesRes.status).toBe(200);
    expect(balancesRes.data.items.map((m: any) => [m.name, m.balance_cents])).toEqual([
      ["Clara Copier", -500],
      ["Anna Admin", 0],
      ["Bram Bakker", 500],
    ]);
  });

  test("any member can delete an open receipt and member_balances recalculates atomically", async () => {
    const freshPb = await startTestPocketBase();
    try {
      const m1 = await freshPb.seedMember({
        email: "a@example.com",
        password: "Password123!",
        name: "Anna",
        role: "admin",
      });
      const m2 = await freshPb.seedMember({
        email: "b@example.com",
        password: "Password123!",
        name: "Bram",
        role: "member",
      });
      const m3 = await freshPb.seedMember({
        email: "c@example.com",
        password: "Password123!",
        name: "Clara",
        role: "member",
      });

      const bramTok = (await freshPb.authMember("b@example.com", "Password123!")).token;
      const claraTok = (await freshPb.authMember("c@example.com", "Password123!")).token;

      // Bram creates an open receipt paid by Anna for €12,00 across all 3
      const createRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: bramTok,
        body: {
          date: "2026-12-03",
          payer: m1.id,
          total_cents: 1450,
          fruit_cents: 250,
          participants: [m1.id, m2.id, m3.id],
        },
      });
      expect(createRes.status).toBe(201);
      const receiptId = createRes.data.receipt.id;

      // Clara (different non-admin member) deletes the open receipt
      const delRes = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "DELETE",
        token: claraTok,
      });
      expect(delRes.status).toBe(204);

      // Receipt and its participants are gone
      const getRes = await freshPb.api(`/api/collections/receipts/records/${receiptId}`, {
        token: bramTok,
      });
      expect(getRes.status).toBe(404);

      const partsRes = await freshPb.api(
        `/api/collections/receipt_participants/records?filter=(receipt='${receiptId}')`,
        { token: bramTok }
      );
      expect(partsRes.status).toBe(200);
      expect(partsRes.data.items).toHaveLength(0);

      // All member balances return to 0
      const balancesRes = await freshPb.api(
        "/api/collections/member_balances/records?filter=(archived=false)&sort=name",
        { token: bramTok }
      );
      expect(balancesRes.data.items.map((m: any) => [m.name, m.balance_cents])).toEqual([
        ["Anna", 0],
        ["Bram", 0],
        ["Clara", 0],
      ]);
    } finally {
      await freshPb.stop();
    }
  });

  test("enforces reimbursement lock: non-admin cannot mark reimbursed or edit/delete reimbursed receipts, while admin can override", async () => {
    const freshPb = await startTestPocketBase();
    try {
      const admin = await freshPb.seedMember({
        email: "admin@example.com",
        password: "Password123!",
        name: "Anna Admin",
        role: "admin",
      });
      const member = await freshPb.seedMember({
        email: "member@example.com",
        password: "Password123!",
        name: "Bram Bakker",
        role: "member",
      });

      const adminTok = (await freshPb.authMember("admin@example.com", "Password123!")).token;
      const memberTok = (await freshPb.authMember("member@example.com", "Password123!")).token;

      // Member creates a receipt with fruit
      const createRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: memberTok,
        body: {
          date: "2026-12-03",
          payer: member.id,
          total_cents: 1300,
          fruit_cents: 500,
          note: "Fruit en brood",
          participants: [admin.id, member.id],
        },
      });
      expect(createRes.status).toBe(201);
      const receiptId = createRes.data.receipt.id;

      // Non-admin cannot change fruit_status to reimbursed
      const nonAdminMark = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: memberTok,
        body: {
          fruit_status: "reimbursed",
        },
      });
      expect(nonAdminMark.status).toBe(403);

      // Admin marks receipt as reimbursed (partial PATCH preserves existing fields & created_by)
      const adminMark = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: adminTok,
        body: {
          fruit_status: "reimbursed",
        },
      });
      expect(adminMark.status).toBe(200);
      expect(adminMark.data.receipt.fruit_status).toBe("reimbursed");
      expect(adminMark.data.receipt.total_cents).toBe(1300);
      expect(adminMark.data.receipt.fruit_cents).toBe(500);
      expect(adminMark.data.receipt.created_by).toBe(member.id);
      expect(adminMark.data.receipt.updated_by).toBe(admin.id);

      // Non-admin is now rejected (403) when trying to PATCH the reimbursed receipt
      const lockedPatch = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: memberTok,
        body: {
          note: "Poging tot wijzigen",
        },
      });
      expect(lockedPatch.status).toBe(403);

      // Non-admin is rejected (403) when trying to DELETE the reimbursed receipt
      const lockedDelete = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "DELETE",
        token: memberTok,
      });
      expect(lockedDelete.status).toBe(403);

      // Admin CAN edit the reimbursed receipt (partial PATCH total_cents 1500 with stored fruit_cents 500 -> €10,00 derived lunch)
      const adminEdit = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: adminTok,
        body: {
          total_cents: 1500,
          note: "Gecorrigeerd door beheerder",
        },
      });
      expect(adminEdit.status).toBe(200);
      expect(adminEdit.data.receipt.total_cents).toBe(1500);
      expect(adminEdit.data.receipt.fruit_cents).toBe(500);
      expect(adminEdit.data.receipt.fruit_status).toBe("reimbursed");
      expect(adminEdit.data.receipt.note).toBe("Gecorrigeerd door beheerder");
      expect(adminEdit.data.receipt.created_by).toBe(member.id);
      expect(adminEdit.data.receipt.updated_by).toBe(admin.id);

      // Verify balances reflect admin edit: member paid 1000, split 500/500 -> admin -500, member +500
      const balAfterEdit = await freshPb.api(
        "/api/collections/member_balances/records?sort=name",
        { token: adminTok }
      );
      expect(balAfterEdit.data.items.map((m: any) => [m.name, m.balance_cents])).toEqual([
        ["Anna Admin", -500],
        ["Bram Bakker", 500],
      ]);

      // Admin CAN delete the reimbursed receipt
      const adminDelete = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "DELETE",
        token: adminTok,
      });
      expect(adminDelete.status).toBe(204);

      const balAfterDel = await freshPb.api(
        "/api/collections/member_balances/records?sort=name",
        { token: adminTok }
      );
      expect(balAfterDel.data.items.map((m: any) => [m.name, m.balance_cents])).toEqual([
        ["Anna Admin", 0],
        ["Bram Bakker", 0],
      ]);
    } finally {
      await freshPb.stop();
    }
  });

  test("rejects unauthenticated, non-existent, and invalid PATCH/DELETE requests without corrupting state, and supports listing receipts with expanded participants", async () => {
    const createRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-11-15",
        payer: clara.id,
        total_cents: 900,
        fruit_cents: 0,
        note: "November lunch",
        participants: [
          { member: anna.id, personal_extra_cents: 100 },
          { member: bram.id, personal_extra_cents: 0 },
        ],
      },
    });
    expect(createRes.status).toBe(201);
    const receiptId = createRes.data.receipt.id;

    // Unauthenticated PATCH & DELETE -> 401
    expect(
      (
        await pb.api(`/api/trektrack/receipts/${receiptId}`, {
          method: "PATCH",
          body: { note: "anon" },
        })
      ).status
    ).toBe(401);
    expect(
      (await pb.api(`/api/trektrack/receipts/${receiptId}`, { method: "DELETE" })).status
    ).toBe(401);

    // Non-existent receipt -> 404
    expect(
      (
        await pb.api("/api/trektrack/receipts/nonexistent1234", {
          method: "PATCH",
          token: bramToken,
          body: { note: "x" },
        })
      ).status
    ).toBe(404);
    expect(
      (
        await pb.api("/api/trektrack/receipts/nonexistent1234", {
          method: "DELETE",
          token: bramToken,
        })
      ).status
    ).toBe(404);

    // Invalid edit (adding archived member) -> 400
    const badPatch = await pb.api(`/api/trektrack/receipts/${receiptId}`, {
      method: "PATCH",
      token: bramToken,
      body: {
        participants: [anna.id, archivedMember.id],
      },
    });
    expect(badPatch.status).toBe(400);

    // Listing receipts newest-first with back-relation expand works cleanly
    const listRes = await pb.api(
      "/api/collections/receipts/records?sort=-date,-created&expand=receipt_participants_via_receipt",
      { token: bramToken }
    );
    expect(listRes.status).toBe(200);
    expect(listRes.data.items.length).toBeGreaterThanOrEqual(2);
    // First item should be the 2026-12-04 receipt, later item should be 2026-11-15
    const dates = listRes.data.items.map((r: any) => String(r.date).slice(0, 10));
    expect(dates[0] >= dates[1]).toBe(true);
    const novReceipt = listRes.data.items.find((r: any) => r.id === receiptId);
    expect(novReceipt).toBeDefined();
    expect(novReceipt.expand.receipt_participants_via_receipt).toHaveLength(2);
  });

  test("partial PATCH updates preserve omitted total_cents or fruit_cents, enforce fruit <= total and Personal Extra <= derived Lunch Total, and reject legacy lunch_cents", async () => {
    const freshPb = await startTestPocketBase();
    try {
      const mAdmin = await freshPb.seedMember({
        email: "padmin@example.com",
        password: "Password123!",
        name: "Anna",
        role: "admin",
      });
      const mBram = await freshPb.seedMember({
        email: "pbram@example.com",
        password: "Password123!",
        name: "Bram",
        role: "member",
      });
      const adminTok = (await freshPb.authMember("padmin@example.com", "Password123!")).token;
      const bramTok = (await freshPb.authMember("pbram@example.com", "Password123!")).token;

      // Start with €10,00 total, €2,00 fruit -> €8,00 derived lunch, Anna €2,00 extra -> Shared Pool €6,00 -> Anna €5,00, Bram €3,00
      const createRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: bramTok,
        body: {
          date: "2026-12-05",
          payer: mAdmin.id,
          total_cents: 1000,
          fruit_cents: 200,
          participants: [
            { member: mAdmin.id, personal_extra_cents: 200 },
            { member: mBram.id, personal_extra_cents: 0 },
          ],
        },
      });
      expect(createRes.status).toBe(201);
      const receiptId = createRes.data.receipt.id;

      // 1. Partial PATCH updating only total_cents (1000 -> 1400, fruit stays 200 -> derived lunch 1200)
      // Shared Pool = 1200 - 200 = 1000 -> Anna 700, Bram 500
      const patchTotalOnly = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: bramTok,
        body: { total_cents: 1400 },
      });
      expect(patchTotalOnly.status).toBe(200);
      expect(patchTotalOnly.data.receipt.total_cents).toBe(1400);
      expect(patchTotalOnly.data.receipt.fruit_cents).toBe(200);
      expect(patchTotalOnly.data.receipt.lunch_cents).toBeUndefined();
      const sharesAfterTotal = new Map<string, number>(
        patchTotalOnly.data.participants.map((p: any) => [p.member, p.share_cents])
      );
      expect(sharesAfterTotal.get(mAdmin.id)).toBe(700);
      expect(sharesAfterTotal.get(mBram.id)).toBe(500);

      // 2. Partial PATCH updating only fruit_cents (200 -> 600, total stays 1400 -> derived lunch 800)
      // Shared Pool = 800 - 200 = 600 -> Anna 500, Bram 300
      const patchFruitOnly = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: bramTok,
        body: { fruit_cents: 600 },
      });
      expect(patchFruitOnly.status).toBe(200);
      expect(patchFruitOnly.data.receipt.total_cents).toBe(1400);
      expect(patchFruitOnly.data.receipt.fruit_cents).toBe(600);
      const sharesAfterFruit = new Map<string, number>(
        patchFruitOnly.data.participants.map((p: any) => [p.member, p.share_cents])
      );
      expect(sharesAfterFruit.get(mAdmin.id)).toBe(500);
      expect(sharesAfterFruit.get(mBram.id)).toBe(300);

      // 3. Reject partial PATCH causing fruit_cents > stored total_cents
      const fruitTooHigh = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: bramTok,
        body: { fruit_cents: 1500 },
      });
      expect(fruitTooHigh.status).toBe(400);

      // 4. Reject partial PATCH causing stored fruit_cents > new total_cents
      const totalTooLow = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: bramTok,
        body: { total_cents: 500 },
      });
      expect(totalTooLow.status).toBe(400);

      // 5. Reject partial PATCH where existing personal_extra_cents (200) exceeds new derived lunch (100)
      const extrasExceedNewLunch = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: bramTok,
        body: { fruit_cents: 1300 },
      });
      expect(extrasExceedNewLunch.status).toBe(400);

      // 6. Reject partial PATCH sending legacy lunch_cents
      const legacyPatch = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: bramTok,
        body: { lunch_cents: 800 },
      });
      expect(legacyPatch.status).toBe(400);
      expect(String(legacyPatch.data?.message || "")).toContain("lunch_cents");

      // 7. Partial PATCH converting to fruit-only (fruit_cents == total_cents) after clearing extras clears participants & balances
      const toFruitOnly = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: bramTok,
        body: {
          fruit_cents: 1400,
          participants: [mAdmin.id, mBram.id],
        },
      });
      expect(toFruitOnly.status).toBe(200);
      expect(toFruitOnly.data.receipt.total_cents).toBe(1400);
      expect(toFruitOnly.data.receipt.fruit_cents).toBe(1400);
      expect(toFruitOnly.data.participants).toEqual([]);

      const balFruitOnly = await freshPb.api(
        "/api/collections/member_balances/records?sort=name",
        { token: bramTok }
      );
      expect(balFruitOnly.data.items.map((m: any) => [m.name, m.balance_cents])).toEqual([
        ["Anna", 0],
        ["Bram", 0],
      ]);

      // 8. Partial PATCH raising total_cents on a fruit-only receipt without providing participants -> 400
      const fruitToLunchNoParticipants = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: bramTok,
        body: { total_cents: 2000 },
      });
      expect(fruitToLunchNoParticipants.status).toBe(400);

      // 9. Lock check (403) still takes precedence over legacy lunch_cents (400) for non-admin
      const markReimbursed = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: adminTok,
        body: { fruit_status: "reimbursed" },
      });
      expect(markReimbursed.status).toBe(200);

      const lockedLegacyPatch = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: bramTok,
        body: { lunch_cents: 500 },
      });
      expect(lockedLegacyPatch.status).toBe(403);
    } finally {
      await freshPb.stop();
    }
  });
});
