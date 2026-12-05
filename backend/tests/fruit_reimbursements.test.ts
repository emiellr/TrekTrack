import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

describe("Fruit reimbursements monthly summary view and status transitions", () => {
  let pb: TestPocketBase;
  let anna: any;
  let bram: any;
  let clara: any;
  let archivedMember: any;
  let annaToken: string;
  let bramToken: string;
  let superuserToken: string;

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
    // Start active so we can record a historical fruit receipt, then archive them.
    archivedMember = await pb.seedMember({
      email: "oud@example.com",
      password: "Password123!",
      name: "Oud Collega",
      role: "member",
      archived: false,
    });

    annaToken = (await pb.authMember("anna@example.com", "Password123!")).token;
    bramToken = (await pb.authMember("bram@example.com", "Password123!")).token;
    superuserToken = await pb.superuserToken();
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("monthly_fruit_summary aggregates fruit_cents per month and member (open vs reimbursed), includes archived members, and excludes fruit_cents=0 receipts", async () => {
    // 2026-11: Bram has 2 fruit receipts (€3,50 open + €2,00 reimbursed), Clara has lunch-only (€0 fruit)
    const novBram1 = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-11-05",
        payer: bram.id,
        total_cents: 1150,
        fruit_cents: 350,
        note: "Appels",
        participants: [anna.id, bram.id],
      },
    });
    expect(novBram1.status).toBe(201);

    const novBram2 = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-11-20",
        payer: bram.id,
        total_cents: 200,
        fruit_cents: 200,
        note: "Bananen",
        participants: [],
      },
    });
    expect(novBram2.status).toBe(201);

    // Mark novBram2 as reimbursed via existing Admin PATCH so view tests both open & reimbursed
    const markNov2 = await pb.api(`/api/trektrack/receipts/${novBram2.data.receipt.id}`, {
      method: "PATCH",
      token: annaToken,
      body: { fruit_status: "reimbursed" },
    });
    expect(markNov2.status).toBe(200);

    // Lunch-only receipt in 2026-11 (fruit_cents = 0) -> must NOT appear in monthly_fruit_summary
    const novClaraLunchOnly = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: annaToken,
      body: {
        date: "2026-11-12",
        payer: clara.id,
        total_cents: 1200,
        fruit_cents: 0,
        note: "Alleen lunch",
        participants: [anna.id, clara.id],
      },
    });
    expect(novClaraLunchOnly.status).toBe(201);

    // 2026-12: Anna (€4,25 open), Bram (€5,00 open), Oud Collega (€6,10 open) -> then archive Oud Collega
    const decAnna = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: annaToken,
      body: {
        date: "2026-12-01",
        payer: anna.id,
        total_cents: 1425,
        fruit_cents: 425,
        note: "Peren",
        participants: [anna.id, bram.id],
      },
    });
    expect(decAnna.status).toBe(201);

    const decBram = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: bram.id,
        total_cents: 500,
        fruit_cents: 500,
        note: "Mandarijnen",
        participants: [],
      },
    });
    expect(decBram.status).toBe(201);

    const decArchived = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: annaToken,
      body: {
        date: "2026-12-02",
        payer: archivedMember.id,
        total_cents: 610,
        fruit_cents: 610,
        note: "Laatste fruit",
        participants: [],
      },
    });
    expect(decArchived.status).toBe(201);

    // Archive Oud Collega after creating their receipt
    const archiveRes = await pb.api(`/api/collections/users/records/${archivedMember.id}`, {
      method: "PATCH",
      token: superuserToken,
      body: { archived: true },
    });
    expect(archiveRes.status).toBe(200);

    // Unauthenticated access should be denied (empty/403 or 401 — PocketBase listRule returns 200 with 0 items or 403)
    const unauthRes = await pb.api("/api/collections/monthly_fruit_summary/records");
    expect(unauthRes.status === 403 || (unauthRes.status === 200 && unauthRes.data.items.length === 0)).toBe(true);

    // Query 2026-11 summary as regular member
    const novSummary = await pb.api(
      '/api/collections/monthly_fruit_summary/records?filter=(month="2026-11")&sort=member_name',
      { token: bramToken }
    );
    expect(novSummary.status).toBe(200);
    expect(novSummary.data.items).toHaveLength(1);
    expect(novSummary.data.items[0]).toMatchObject({
      id: `2026-11_${bram.id}`,
      month: "2026-11",
      member: bram.id,
      member_name: "Bram Bakker",
      member_email: "bram@example.com",
      member_archived: false,
      open_cents: 350,
      reimbursed_cents: 200,
      total_cents: 550,
      open_count: 1,
      reimbursed_count: 1,
      receipt_count: 2,
    });

    // Query 2026-12 summary: includes Anna, Bram, and Archived Member
    const decSummary = await pb.api(
      '/api/collections/monthly_fruit_summary/records?filter=(month="2026-12")&sort=member_name',
      { token: annaToken }
    );
    expect(decSummary.status).toBe(200);
    expect(decSummary.data.items).toHaveLength(3);
    expect(
      decSummary.data.items.map((row: any) => ({
        id: row.id,
        month: row.month,
        member: row.member,
        member_name: row.member_name,
        member_archived: row.member_archived,
        open_cents: row.open_cents,
        reimbursed_cents: row.reimbursed_cents,
        total_cents: row.total_cents,
        open_count: row.open_count,
        reimbursed_count: row.reimbursed_count,
        receipt_count: row.receipt_count,
      }))
    ).toEqual([
      {
        id: `2026-12_${anna.id}`,
        month: "2026-12",
        member: anna.id,
        member_name: "Anna Admin",
        member_archived: false,
        open_cents: 425,
        reimbursed_cents: 0,
        total_cents: 425,
        open_count: 1,
        reimbursed_count: 0,
        receipt_count: 1,
      },
      {
        id: `2026-12_${bram.id}`,
        month: "2026-12",
        member: bram.id,
        member_name: "Bram Bakker",
        member_archived: false,
        open_cents: 500,
        reimbursed_cents: 0,
        total_cents: 500,
        open_count: 1,
        reimbursed_count: 0,
        receipt_count: 1,
      },
      {
        id: `2026-12_${archivedMember.id}`,
        month: "2026-12",
        member: archivedMember.id,
        member_name: "Oud Collega",
        member_archived: true,
        open_cents: 610,
        reimbursed_cents: 0,
        total_cents: 610,
        open_count: 1,
        reimbursed_count: 0,
        receipt_count: 1,
      },
    ]);
  });

  test("admin can mark individual and bulk monthly fruit reimbursements as reimbursed and revert to open, while non-admin receives 403", async () => {
    const freshPb = await startTestPocketBase();
    try {
      const admin = await freshPb.seedMember({
        email: "admin@example.com",
        password: "Password123!",
        name: "Anna Admin",
        role: "admin",
      });
      const member = await freshPb.seedMember({
        email: "bram@example.com",
        password: "Password123!",
        name: "Bram Bakker",
        role: "member",
      });
      const other = await freshPb.seedMember({
        email: "clara@example.com",
        password: "Password123!",
        name: "Clara Copier",
        role: "member",
      });

      const adminTok = (await freshPb.authMember("admin@example.com", "Password123!")).token;
      const memberTok = (await freshPb.authMember("bram@example.com", "Password123!")).token;

      // Seed 3 fruit receipts for Bram in 2026-12, 1 lunch-only receipt for Bram in 2026-12,
      // 1 fruit receipt for Bram in 2026-11, and 1 fruit receipt for Clara in 2026-12.
      const dec1 = (
        await freshPb.api("/api/trektrack/receipts", {
          method: "POST",
          token: memberTok,
          body: {
            date: "2026-12-01",
            payer: member.id,
            total_cents: 900,
            fruit_cents: 300,
            note: "Appels 1",
            participants: [admin.id, member.id],
          },
        })
      ).data.receipt;

      const dec2 = (
        await freshPb.api("/api/trektrack/receipts", {
          method: "POST",
          token: memberTok,
          body: {
            date: "2026-12-05",
            payer: member.id,
            total_cents: 450,
            fruit_cents: 450,
            note: "Bananen 2",
            participants: [],
          },
        })
      ).data.receipt;

      const dec3 = (
        await freshPb.api("/api/trektrack/receipts", {
          method: "POST",
          token: memberTok,
          body: {
            date: "2026-12-10",
            payer: member.id,
            total_cents: 250,
            fruit_cents: 250,
            note: "Druiven 3",
            participants: [],
          },
        })
      ).data.receipt;

      const decLunchOnly = (
        await freshPb.api("/api/trektrack/receipts", {
          method: "POST",
          token: memberTok,
          body: {
            date: "2026-12-06",
            payer: member.id,
            total_cents: 800,
            fruit_cents: 0,
            note: "Broodjes",
            participants: [admin.id, member.id],
          },
        })
      ).data.receipt;

      const nov1 = (
        await freshPb.api("/api/trektrack/receipts", {
          method: "POST",
          token: memberTok,
          body: {
            date: "2026-11-28",
            payer: member.id,
            total_cents: 500,
            fruit_cents: 500,
            note: "November fruit",
            participants: [],
          },
        })
      ).data.receipt;

      const decClara = (
        await freshPb.api("/api/trektrack/receipts", {
          method: "POST",
          token: memberTok,
          body: {
            date: "2026-12-04",
            payer: other.id,
            total_cents: 400,
            fruit_cents: 400,
            note: "Clara fruit",
            participants: [],
          },
        })
      ).data.receipt;

      // Unauthenticated -> 401
      const unauth = await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
        method: "POST",
        body: { status: "reimbursed", receipt_ids: [dec1.id] },
      });
      expect(unauth.status).toBe(401);

      // Non-admin member -> 403 (both single & bulk)
      const memberSingle = await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
        method: "POST",
        token: memberTok,
        body: { status: "reimbursed", receipt_ids: [dec1.id] },
      });
      expect(memberSingle.status).toBe(403);

      const memberBulk = await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
        method: "POST",
        token: memberTok,
        body: { status: "reimbursed", member: member.id, month: "2026-12" },
      });
      expect(memberBulk.status).toBe(403);

      // Admin marks single receipt (dec1) as reimbursed
      const singleMark = await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
        method: "POST",
        token: adminTok,
        body: { status: "reimbursed", receipt_ids: [dec1.id] },
      });
      expect(singleMark.status).toBe(200);
      expect(singleMark.data.status).toBe("reimbursed");
      expect(singleMark.data.updated_count).toBe(1);
      expect(singleMark.data.updated_ids).toEqual([dec1.id]);

      const dec1After = await freshPb.api(`/api/collections/receipts/records/${dec1.id}`, {
        token: adminTok,
      });
      expect(dec1After.data.fruit_status).toBe("reimbursed");
      expect(dec1After.data.created_by).toBe(member.id);
      expect(dec1After.data.updated_by).toBe(admin.id);

      // Summary reflects €3,00 reimbursed and €7,00 open for Bram in 2026-12
      const summaryAfterSingle = await freshPb.api(
        `/api/collections/monthly_fruit_summary/records/2026-12_${member.id}`,
        { token: adminTok }
      );
      expect(summaryAfterSingle.status).toBe(200);
      expect(summaryAfterSingle.data).toMatchObject({
        open_cents: 700,
        reimbursed_cents: 300,
        total_cents: 1000,
        open_count: 2,
        reimbursed_count: 1,
        receipt_count: 3,
      });

      // Admin bulk marks remaining open 2026-12 fruit receipts for Bram as reimbursed
      const bulkMark = await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
        method: "POST",
        token: adminTok,
        body: { status: "reimbursed", member: member.id, month: "2026-12" },
      });
      expect(bulkMark.status).toBe(200);
      expect(bulkMark.data.updated_count).toBe(2);
      expect(bulkMark.data.updated_ids.sort()).toEqual([dec2.id, dec3.id].sort());

      // Bram's 2026-12 summary is now fully reimbursed
      const summaryAfterBulk = await freshPb.api(
        `/api/collections/monthly_fruit_summary/records/2026-12_${member.id}`,
        { token: adminTok }
      );
      expect(summaryAfterBulk.data).toMatchObject({
        open_cents: 0,
        reimbursed_cents: 1000,
        total_cents: 1000,
        open_count: 0,
        reimbursed_count: 3,
        receipt_count: 3,
      });

      // Lunch-only receipt, Bram's November receipt, and Clara's December receipt remain open!
      const lunchOnlyAfter = await freshPb.api(`/api/collections/receipts/records/${decLunchOnly.id}`, {
        token: adminTok,
      });
      expect(lunchOnlyAfter.data.fruit_status).toBe("open");

      const novAfter = await freshPb.api(`/api/collections/receipts/records/${nov1.id}`, {
        token: adminTok,
      });
      expect(novAfter.data.fruit_status).toBe("open");

      const claraAfter = await freshPb.api(`/api/collections/receipts/records/${decClara.id}`, {
        token: adminTok,
      });
      expect(claraAfter.data.fruit_status).toBe("open");

      // Admin reverts a single receipt (dec2) back to open
      const revertSingle = await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
        method: "POST",
        token: adminTok,
        body: { status: "open", receipt_ids: [dec2.id] },
      });
      expect(revertSingle.status).toBe(200);
      expect(revertSingle.data.updated_count).toBe(1);
      expect(revertSingle.data.updated_ids).toEqual([dec2.id]);

      const summaryAfterRevert = await freshPb.api(
        `/api/collections/monthly_fruit_summary/records/2026-12_${member.id}`,
        { token: adminTok }
      );
      expect(summaryAfterRevert.data).toMatchObject({
        open_cents: 450,
        reimbursed_cents: 550,
        total_cents: 1000,
        open_count: 1,
        reimbursed_count: 2,
      });

      // Admin bulk reverts all of Bram's 2026-12 fruit receipts back to open
      const revertBulk = await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
        method: "POST",
        token: adminTok,
        body: { status: "open", member: member.id, month: "2026-12" },
      });
      expect(revertBulk.status).toBe(200);
      expect(revertBulk.data.updated_count).toBe(2);

      // Validation errors & atomicity: invalid status, missing target, malformed month, lunch-only receipt, missing receipt
      expect(
        (
          await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
            method: "POST",
            token: adminTok,
            body: { status: "paid", receipt_ids: [dec1.id] },
          })
        ).status
      ).toBe(400);

      expect(
        (
          await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
            method: "POST",
            token: adminTok,
            body: { status: "reimbursed" },
          })
        ).status
      ).toBe(400);

      expect(
        (
          await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
            method: "POST",
            token: adminTok,
            body: { status: "reimbursed", member: member.id, month: "2026-13" },
          })
        ).status
      ).toBe(400);

      // Trying to mark [dec1, decLunchOnly] must fail atomically (400) and leave dec1 untouched!
      const badBatch = await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
        method: "POST",
        token: adminTok,
        body: { status: "reimbursed", receipt_ids: [dec1.id, decLunchOnly.id] },
      });
      expect(badBatch.status).toBe(400);
      const dec1StillOpen = await freshPb.api(`/api/collections/receipts/records/${dec1.id}`, {
        token: adminTok,
      });
      expect(dec1StillOpen.data.fruit_status).toBe("open");

      // Missing receipt ID -> 404
      const missingRes = await freshPb.api("/api/trektrack/fruit-reimbursements/mark", {
        method: "POST",
        token: adminTok,
        body: { status: "reimbursed", receipt_ids: ["doesnotexist123"] },
      });
      expect(missingRes.status).toBe(404);
    } finally {
      await freshPb.stop();
    }
  });
});
