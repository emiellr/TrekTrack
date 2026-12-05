import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

describe("member_lunch_statistics and lunch_totals views", () => {
  let pb: TestPocketBase;
  let admin: any;
  let bram: any;
  let clara: any;
  let daan: any;
  let adminToken: string;
  let bramToken: string;

  beforeAll(async () => {
    pb = await startTestPocketBase();
    admin = await pb.seedMember({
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
    daan = await pb.seedMember({
      email: "daan@example.com",
      password: "Password123!",
      name: "Daan Dekker",
      role: "member",
    });
    adminToken = (await pb.authMember("anna@example.com", "Password123!")).token;
    bramToken = (await pb.authMember("bram@example.com", "Password123!")).token;
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("requires auth and returns zeroed statistics when no lunch receipts exist", async () => {
    const anonMemberStats = await pb.api("/api/collections/member_lunch_statistics/records");
    expect(anonMemberStats.status).toBe(200);
    expect(anonMemberStats.data.items).toEqual([]);

    const anonOverview = await pb.api("/api/collections/lunch_totals/records");
    expect(anonOverview.status).toBe(200);
    expect(anonOverview.data.items).toEqual([]);

    const overviewRes = await pb.api("/api/collections/lunch_totals/records", {
      token: bramToken,
    });
    expect(overviewRes.status).toBe(200);
    expect(overviewRes.data.items).toHaveLength(1);
    expect(overviewRes.data.items[0]).toMatchObject({
      id: "overall",
      total_lunch_runs: 0,
      total_lunch_cents: 0,
      total_participations: 0,
      avg_cost_per_participant_cents: 0,
    });

    const memberStatsRes = await pb.api(
      "/api/collections/member_lunch_statistics/records?sort=name",
      { token: bramToken }
    );
    expect(memberStatsRes.status).toBe(200);
    expect(memberStatsRes.data.items).toHaveLength(4);

    const annaRow = memberStatsRes.data.items.find((r: any) => r.id === admin.id);
    expect(annaRow).toMatchObject({
      id: admin.id,
      name: "Anna Admin",
      email: "anna@example.com",
      role: "admin",
      archived: false,
      times_paid: 0,
      total_lunch_paid_cents: 0,
      lunch_participations: 0,
      total_lunch_share_cents: 0,
      avg_lunch_cost_cents: 0,
    });
  });

  test("computes accurate times paid and average lunch cost per participant across mixed receipts, excluding fruit-only receipts and settlements", async () => {
    // Receipt 1: Anna pays €21,00 total including €6,00 fruit (-> €15,00 derived lunch) for Anna, Bram, Clara (€5,00 each; fruit excluded)
    const r1 = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-01",
        payer: admin.id,
        total_cents: 2100,
        fruit_cents: 600,
        participants: [admin.id, bram.id, clara.id],
      },
    });
    expect(r1.status).toBe(201);

    // Receipt 2: Anna pays €12,00 lunch for Bram (€2,00 personal extra -> €7,00) & Clara (€5,00); Anna not participating
    const r2 = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: adminToken,
      body: {
        date: "2026-12-02",
        payer: admin.id,
        total_cents: 1200,
        fruit_cents: 0,
        participants: [
          { member: bram.id, personal_extra_cents: 200 },
          { member: clara.id, personal_extra_cents: 0 },
        ],
      },
    });
    expect(r2.status).toBe(201);

    // Receipt 3: Daan pays €10,00 lunch for Anna & Daan (€5,00 each)
    const r3 = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: adminToken,
      body: {
        date: "2026-12-03",
        payer: daan.id,
        total_cents: 1000,
        fruit_cents: 0,
        participants: [admin.id, daan.id],
      },
    });
    expect(r3.status).toBe(201);

    // Fruit-only Receipt: Bram pays €18,50 total == €18,50 fruit (-> €0,00 derived lunch; must NOT count as lunch run or times_paid)
    const fruitOnly = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-04",
        payer: bram.id,
        total_cents: 1850,
        fruit_cents: 1850,
        participants: [],
      },
    });
    expect(fruitOnly.status).toBe(201);

    // Settlements: must NOT affect times_paid, totals, or averages
    const s1 = await pb.api("/api/collections/settlements/records", {
      method: "POST",
      token: adminToken,
      body: {
        member: bram.id,
        amount_cents: 2500,
        date: "2026-12-04",
        note: "Startsaldo",
      },
    });
    expect(s1.status).toBe(200);

    const s2 = await pb.api("/api/collections/settlements/records", {
      method: "POST",
      token: adminToken,
      body: {
        member: daan.id,
        amount_cents: -1000,
        date: "2026-12-04",
        note: "Uitdiensttreding",
      },
    });
    expect(s2.status).toBe(200);

    // Overall: 3 lunch runs, 1500+1200+1000 = 3700 cents, 3+2+2 = 7 participations -> ROUND(3700/7) = 529
    const overviewRes = await pb.api("/api/collections/lunch_totals/records", {
      token: bramToken,
    });
    expect(overviewRes.status).toBe(200);
    expect(overviewRes.data.items).toHaveLength(1);
    expect(overviewRes.data.items[0]).toMatchObject({
      id: "overall",
      total_lunch_runs: 3,
      total_lunch_cents: 3700,
      total_participations: 7,
      avg_cost_per_participant_cents: 529,
    });

    // Per-member stats
    const memberStatsRes = await pb.api(
      "/api/collections/member_lunch_statistics/records?sort=-times_paid,name",
      { token: bramToken }
    );
    expect(memberStatsRes.status).toBe(200);
    const byId = new Map<string, any>(
      memberStatsRes.data.items.map((row: any) => [row.id, row])
    );

    expect(byId.get(admin.id)).toMatchObject({
      name: "Anna Admin",
      archived: false,
      times_paid: 2,
      total_lunch_paid_cents: 2700,
      lunch_participations: 2,
      total_lunch_share_cents: 1000,
      avg_lunch_cost_cents: 500,
    });
    expect(byId.get(bram.id)).toMatchObject({
      name: "Bram Bakker",
      archived: false,
      times_paid: 0,
      total_lunch_paid_cents: 0,
      lunch_participations: 2,
      total_lunch_share_cents: 1200,
      avg_lunch_cost_cents: 600,
    });
    expect(byId.get(clara.id)).toMatchObject({
      name: "Clara Copier",
      archived: false,
      times_paid: 0,
      total_lunch_paid_cents: 0,
      lunch_participations: 2,
      total_lunch_share_cents: 1000,
      avg_lunch_cost_cents: 500,
    });
    expect(byId.get(daan.id)).toMatchObject({
      name: "Daan Dekker",
      archived: false,
      times_paid: 1,
      total_lunch_paid_cents: 1000,
      lunch_participations: 1,
      total_lunch_share_cents: 500,
      avg_lunch_cost_cents: 500,
    });

    // Archive Daan and verify archived member handling + recalculation after deleting a receipt
    const archiveRes = await pb.api(`/api/collections/users/records/${daan.id}`, {
      method: "PATCH",
      token: adminToken,
      body: { archived: true },
    });
    expect(archiveRes.status).toBe(200);

    // Unfiltered view preserves Archived Member's historical stats with archived=true
    const allAfterArchive = await pb.api("/api/collections/member_lunch_statistics/records", {
      token: bramToken,
    });
    expect(allAfterArchive.status).toBe(200);
    const archivedDaan = allAfterArchive.data.items.find((r: any) => r.id === daan.id);
    expect(archivedDaan).toMatchObject({
      id: daan.id,
      name: "Daan Dekker",
      archived: true,
      times_paid: 1,
      total_lunch_paid_cents: 1000,
      lunch_participations: 1,
      avg_lunch_cost_cents: 500,
    });

    // Active-only filter excludes Archived Member cleanly
    const activeAfterArchive = await pb.api(
      "/api/collections/member_lunch_statistics/records?filter=(archived=false)&sort=-times_paid,name",
      { token: bramToken }
    );
    expect(activeAfterArchive.status).toBe(200);
    expect(activeAfterArchive.data.items.map((r: any) => r.id)).toEqual([
      admin.id,
      bram.id,
      clara.id,
    ]);

    // Overall average still includes historical lunch receipts from the Archived Member
    const overviewAfterArchive = await pb.api(
      "/api/collections/lunch_totals/records",
      { token: bramToken }
    );
    expect(overviewAfterArchive.data.items[0]).toMatchObject({
      total_lunch_runs: 3,
      total_lunch_cents: 3700,
      total_participations: 7,
      avg_cost_per_participant_cents: 529,
    });

    // Deleting Receipt 3 (Daan's €10,00 lunch) updates both views immediately:
    // Remaining: R1 (1500, 3 parts) + R2 (1200, 2 parts) => 2700 / 5 = 540 cents p.p.
    const superToken = await pb.superuserToken();
    const deleteRes = await pb.api(`/api/collections/receipts/records/${r3.data.receipt.id}`, {
      method: "DELETE",
      token: superToken,
    });
    expect(deleteRes.status).toBe(204);

    const overviewAfterDelete = await pb.api(
      "/api/collections/lunch_totals/records",
      { token: bramToken }
    );
    expect(overviewAfterDelete.data.items[0]).toMatchObject({
      total_lunch_runs: 2,
      total_lunch_cents: 2700,
      total_participations: 5,
      avg_cost_per_participant_cents: 540,
    });

    const daanAfterDelete = await pb.api(
      `/api/collections/member_lunch_statistics/records/${daan.id}`,
      { token: bramToken }
    );
    expect(daanAfterDelete.status).toBe(200);
    expect(daanAfterDelete.data).toMatchObject({
      times_paid: 0,
      total_lunch_paid_cents: 0,
      lunch_participations: 0,
      total_lunch_share_cents: 0,
      avg_lunch_cost_cents: 0,
    });
  });
});
