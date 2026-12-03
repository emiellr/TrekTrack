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
      email: "anna@mett.nl",
      password: "Password123!",
      name: "Anna Admin",
      role: "admin",
    });
    bram = await pb.seedMember({
      email: "bram@mett.nl",
      password: "Password123!",
      name: "Bram Bakker",
      role: "member",
    });
    clara = await pb.seedMember({
      email: "clara@mett.nl",
      password: "Password123!",
      name: "Clara Copier",
      role: "member",
    });
    archivedMember = await pb.seedMember({
      email: "oud@mett.nl",
      password: "Password123!",
      name: "Oud Collega",
      role: "member",
      archived: true,
    });

    annaToken = (await pb.authMember("anna@mett.nl", "Password123!")).token;
    bramToken = (await pb.authMember("bram@mett.nl", "Password123!")).token;
    claraToken = (await pb.authMember("clara@mett.nl", "Password123!")).token;
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("any member can edit an open receipt, recalculating shares and member_balances while preserving created_by and updating updated_by", async () => {
    // Bram creates a €12,00 receipt paid by Anna for Anna, Bram, Clara (€4,00 each)
    const createRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 1200,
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
    // Payer changes to Bram, lunch becomes €10,00 for Bram and Clara (€5,00 each), fruit becomes €4,50
    const patchRes = await pb.api(`/api/trektrack/receipts/${receiptId}`, {
      method: "PATCH",
      token: claraToken,
      body: {
        date: "2026-12-04",
        payer: bram.id,
        lunch_cents: 1000,
        fruit_cents: 450,
        note: "Aangepaste notitie",
        participants: [bram.id, clara.id],
      },
    });

    expect(patchRes.status).toBe(200);
    expect(patchRes.data.receipt.id).toBe(receiptId);
    expect(patchRes.data.receipt.date.startsWith("2026-12-04")).toBe(true);
    expect(patchRes.data.receipt.payer).toBe(bram.id);
    expect(patchRes.data.receipt.lunch_cents).toBe(1000);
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
        email: "a@mett.nl",
        password: "Password123!",
        name: "Anna",
        role: "admin",
      });
      const m2 = await freshPb.seedMember({
        email: "b@mett.nl",
        password: "Password123!",
        name: "Bram",
        role: "member",
      });
      const m3 = await freshPb.seedMember({
        email: "c@mett.nl",
        password: "Password123!",
        name: "Clara",
        role: "member",
      });

      const bramTok = (await freshPb.authMember("b@mett.nl", "Password123!")).token;
      const claraTok = (await freshPb.authMember("c@mett.nl", "Password123!")).token;

      // Bram creates an open receipt paid by Anna for €12,00 across all 3
      const createRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: bramTok,
        body: {
          date: "2026-12-03",
          payer: m1.id,
          lunch_cents: 1200,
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
        email: "admin@mett.nl",
        password: "Password123!",
        name: "Anna Admin",
        role: "admin",
      });
      const member = await freshPb.seedMember({
        email: "member@mett.nl",
        password: "Password123!",
        name: "Bram Bakker",
        role: "member",
      });

      const adminTok = (await freshPb.authMember("admin@mett.nl", "Password123!")).token;
      const memberTok = (await freshPb.authMember("member@mett.nl", "Password123!")).token;

      // Member creates a receipt with fruit
      const createRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: memberTok,
        body: {
          date: "2026-12-03",
          payer: member.id,
          lunch_cents: 800,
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
      expect(adminMark.data.receipt.lunch_cents).toBe(800);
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

      // Admin CAN edit the reimbursed receipt (and recalculate balances)
      const adminEdit = await freshPb.api(`/api/trektrack/receipts/${receiptId}`, {
        method: "PATCH",
        token: adminTok,
        body: {
          lunch_cents: 1000,
          note: "Gecorrigeerd door beheerder",
        },
      });
      expect(adminEdit.status).toBe(200);
      expect(adminEdit.data.receipt.lunch_cents).toBe(1000);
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
        lunch_cents: 900,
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
});
