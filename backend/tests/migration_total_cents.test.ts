import { copyFileSync, mkdtempSync, readdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

const BACKEND_ROOT = path.resolve(import.meta.dir, "..");
const MIGRATIONS_DIR = path.join(BACKEND_ROOT, "pb_migrations");
const TARGET_MIGRATION_PREFIX = "1733000012_";

describe("Forward migration 1733000012 (lunch_cents -> total_cents)", () => {
  test("backfills total_cents = lunch_cents + fruit_cents, drops lunch_cents, and preserves balances, fruit summaries, and lunch statistics", async () => {
    const dataDir = mkdtempSync(path.join(tmpdir(), "trektrack-mig-data-"));
    const preMigrationsDir = mkdtempSync(path.join(tmpdir(), "trektrack-mig-pre-"));
    const emptyHooksDir = mkdtempSync(path.join(tmpdir(), "trektrack-mig-hooks-"));

    let prePb: TestPocketBase | null = null;
    let postPb: TestPocketBase | null = null;

    try {
      // Copy all migrations prior to 1733000012 into the pre-migration directory.
      for (const file of readdirSync(MIGRATIONS_DIR).sort()) {
        if (file < TARGET_MIGRATION_PREFIX) {
          copyFileSync(path.join(MIGRATIONS_DIR, file), path.join(preMigrationsDir, file));
        }
      }

      // 1. Boot pre-migration PocketBase (schema still has lunch_cents, no total_cents).
      prePb = await startTestPocketBase({
        dataDir,
        migrationsDir: preMigrationsDir,
        hooksDir: emptyHooksDir,
        keepDataDir: true,
      });

      const anna = await prePb.seedMember({
        email: "anna@example.com",
        password: "Password123!",
        name: "Anna",
        role: "admin",
      });
      const bram = await prePb.seedMember({
        email: "bram@example.com",
        password: "Password123!",
        name: "Bram",
        role: "member",
      });
      const clara = await prePb.seedMember({
        email: "clara@example.com",
        password: "Password123!",
        name: "Clara",
        role: "member",
      });

      const suToken = await prePb.superuserToken();
      const annaTokenPre = (await prePb.authMember("anna@example.com", "Password123!")).token;

      // Seed legacy mixed receipt: €10,00 lunch + €2,50 fruit (Anna pays, Anna & Bram split €5,00 each)
      const mixedRec = await prePb.api("/api/collections/receipts/records", {
        method: "POST",
        token: suToken,
        body: {
          date: "2026-12-01",
          payer: anna.id,
          lunch_cents: 1000,
          fruit_cents: 250,
          fruit_status: "open",
          note: "Mixed legacy receipt",
          source: "manual",
          created_by: anna.id,
          updated_by: anna.id,
        },
      });
      expect(mixedRec.status).toBe(200);
      const mixedId = mixedRec.data.id;

      for (const memberId of [anna.id, bram.id]) {
        const p = await prePb.api("/api/collections/receipt_participants/records", {
          method: "POST",
          token: suToken,
          body: {
            receipt: mixedId,
            member: memberId,
            personal_extra_cents: 0,
            share_cents: 500,
          },
        });
        expect(p.status).toBe(200);
      }

      // Seed legacy lunch-only receipt: €9,00 lunch + €0 fruit (Bram pays, all 3 split €3,00 each)
      const lunchOnlyRec = await prePb.api("/api/collections/receipts/records", {
        method: "POST",
        token: suToken,
        body: {
          date: "2026-12-02",
          payer: bram.id,
          lunch_cents: 900,
          fruit_cents: 0,
          fruit_status: "open",
          note: "Lunch-only legacy receipt",
          source: "manual",
          created_by: bram.id,
          updated_by: bram.id,
        },
      });
      expect(lunchOnlyRec.status).toBe(200);
      const lunchOnlyId = lunchOnlyRec.data.id;

      for (const memberId of [anna.id, bram.id, clara.id]) {
        const p = await prePb.api("/api/collections/receipt_participants/records", {
          method: "POST",
          token: suToken,
          body: {
            receipt: lunchOnlyId,
            member: memberId,
            personal_extra_cents: 0,
            share_cents: 300,
          },
        });
        expect(p.status).toBe(200);
      }

      // Seed legacy fruit-only receipt: €0 lunch + €8,50 fruit (Clara pays, 0 participants)
      const fruitOnlyRec = await prePb.api("/api/collections/receipts/records", {
        method: "POST",
        token: suToken,
        body: {
          date: "2026-12-03",
          payer: clara.id,
          lunch_cents: 0,
          fruit_cents: 850,
          fruit_status: "open",
          note: "Fruit-only legacy receipt",
          source: "manual",
          created_by: clara.id,
          updated_by: clara.id,
        },
      });
      expect(fruitOnlyRec.status).toBe(200);
      const fruitOnlyId = fruitOnlyRec.data.id;

      // Seed settlement for Clara (+100 cents)
      const settRec = await prePb.api("/api/collections/settlements/records", {
        method: "POST",
        token: suToken,
        body: {
          member: clara.id,
          amount_cents: 100,
          date: "2026-12-03",
          note: "Opening settlement",
          created_by: anna.id,
        },
      });
      expect(settRec.status).toBe(200);

      // Capture pre-migration view snapshots
      const preBalances = (
        await prePb.api("/api/collections/member_balances/records?sort=name", {
          token: annaTokenPre,
        })
      ).data.items.map((m: any) => [m.name, m.balance_cents]);
      expect(preBalances).toEqual([
        ["Anna", 200],
        ["Bram", 100],
        ["Clara", -200],
      ]);

      const preMemberStats = (
        await prePb.api("/api/collections/member_lunch_statistics/records?sort=name", {
          token: annaTokenPre,
        })
      ).data.items.map((row: any) => ({
        name: row.name,
        times_paid: row.times_paid,
        total_lunch_paid_cents: row.total_lunch_paid_cents,
        lunch_participations: row.lunch_participations,
        total_lunch_share_cents: row.total_lunch_share_cents,
        avg_lunch_cost_cents: row.avg_lunch_cost_cents,
      }));
      expect(preMemberStats).toEqual([
        {
          name: "Anna",
          times_paid: 1,
          total_lunch_paid_cents: 1000,
          lunch_participations: 2,
          total_lunch_share_cents: 800,
          avg_lunch_cost_cents: 400,
        },
        {
          name: "Bram",
          times_paid: 1,
          total_lunch_paid_cents: 900,
          lunch_participations: 2,
          total_lunch_share_cents: 800,
          avg_lunch_cost_cents: 400,
        },
        {
          name: "Clara",
          times_paid: 0,
          total_lunch_paid_cents: 0,
          lunch_participations: 1,
          total_lunch_share_cents: 300,
          avg_lunch_cost_cents: 300,
        },
      ]);

      const preLunchTotals = (
        await prePb.api("/api/collections/lunch_totals/records/overall", {
          token: annaTokenPre,
        })
      ).data;
      expect(preLunchTotals).toMatchObject({
        total_lunch_runs: 2,
        total_lunch_cents: 1900,
        total_participations: 5,
        avg_cost_per_participant_cents: 380,
      });

      const preFruitSummary = (
        await prePb.api("/api/collections/monthly_fruit_summary/records?sort=member_name", {
          token: annaTokenPre,
        })
      ).data.items.map((r: any) => [r.member_name, r.total_cents]);
      expect(preFruitSummary).toEqual([
        ["Anna", 250],
        ["Clara", 850],
      ]);

      // 2. Stop pre-migration instance while preserving dataDir.
      await prePb.stop();
      prePb = null;

      // 3. Boot PocketBase on the same dataDir with ALL migrations (including 1733000012) & real hooks.
      postPb = await startTestPocketBase({
        dataDir,
        keepDataDir: true,
      });

      const annaTokenPost = (await postPb.authMember("anna@example.com", "Password123!")).token;

      // 4. Verify receipts were backfilled cleanly and lunch_cents column is gone.
      const postMixed = await postPb.api(`/api/collections/receipts/records/${mixedId}`, {
        token: annaTokenPost,
      });
      expect(postMixed.status).toBe(200);
      expect(postMixed.data.total_cents).toBe(1250);
      expect(postMixed.data.fruit_cents).toBe(250);
      expect(postMixed.data.lunch_cents).toBeUndefined();

      const postLunchOnly = await postPb.api(`/api/collections/receipts/records/${lunchOnlyId}`, {
        token: annaTokenPost,
      });
      expect(postLunchOnly.status).toBe(200);
      expect(postLunchOnly.data.total_cents).toBe(900);
      expect(postLunchOnly.data.fruit_cents).toBe(0);
      expect(postLunchOnly.data.lunch_cents).toBeUndefined();

      const postFruitOnly = await postPb.api(`/api/collections/receipts/records/${fruitOnlyId}`, {
        token: annaTokenPost,
      });
      expect(postFruitOnly.status).toBe(200);
      expect(postFruitOnly.data.total_cents).toBe(850);
      expect(postFruitOnly.data.fruit_cents).toBe(850);
      expect(postFruitOnly.data.lunch_cents).toBeUndefined();

      // 5. Verify all four read-model views remain 100% identical after migration.
      const postBalances = (
        await postPb.api("/api/collections/member_balances/records?sort=name", {
          token: annaTokenPost,
        })
      ).data.items.map((m: any) => [m.name, m.balance_cents]);
      expect(postBalances).toEqual(preBalances);

      const postMemberStats = (
        await postPb.api("/api/collections/member_lunch_statistics/records?sort=name", {
          token: annaTokenPost,
        })
      ).data.items.map((row: any) => ({
        name: row.name,
        times_paid: row.times_paid,
        total_lunch_paid_cents: row.total_lunch_paid_cents,
        lunch_participations: row.lunch_participations,
        total_lunch_share_cents: row.total_lunch_share_cents,
        avg_lunch_cost_cents: row.avg_lunch_cost_cents,
      }));
      expect(postMemberStats).toEqual(preMemberStats);

      const postLunchTotals = (
        await postPb.api("/api/collections/lunch_totals/records/overall", {
          token: annaTokenPost,
        })
      ).data;
      expect(postLunchTotals).toMatchObject({
        total_lunch_runs: preLunchTotals.total_lunch_runs,
        total_lunch_cents: preLunchTotals.total_lunch_cents,
        total_participations: preLunchTotals.total_participations,
        avg_cost_per_participant_cents: preLunchTotals.avg_cost_per_participant_cents,
      });

      const postFruitSummary = (
        await postPb.api("/api/collections/monthly_fruit_summary/records?sort=member_name", {
          token: annaTokenPost,
        })
      ).data.items.map((r: any) => [r.member_name, r.total_cents]);
      expect(postFruitSummary).toEqual(preFruitSummary);

      // 6. Verify writing a new receipt on the migrated database works seamlessly.
      const newReceiptRes = await postPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: annaTokenPost,
        body: {
          date: "2026-12-05",
          payer: anna.id,
          total_cents: 1000,
          fruit_cents: 200,
          participants: [anna.id, bram.id],
        },
      });
      expect(newReceiptRes.status).toBe(201);
      expect(newReceiptRes.data.receipt.total_cents).toBe(1000);
      expect(newReceiptRes.data.receipt.fruit_cents).toBe(200);

      const balancesAfterNew = (
        await postPb.api("/api/collections/member_balances/records?sort=name", {
          token: annaTokenPost,
        })
      ).data.items.map((m: any) => [m.name, m.balance_cents]);
      expect(balancesAfterNew).toEqual([
        ["Anna", 600],
        ["Bram", -300],
        ["Clara", -200],
      ]);

      const totalsAfterNew = (
        await postPb.api("/api/collections/lunch_totals/records/overall", {
          token: annaTokenPost,
        })
      ).data;
      expect(totalsAfterNew).toMatchObject({
        total_lunch_runs: 3,
        total_lunch_cents: 2700,
        total_participations: 7,
      });
    } finally {
      await prePb?.stop();
      await postPb?.stop();
      rmSync(dataDir, { recursive: true, force: true });
      rmSync(preMigrationsDir, { recursive: true, force: true });
      rmSync(emptyHooksDir, { recursive: true, force: true });
    }
  });
});
