import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

describe("Admin member management, archiving, and settlements", () => {
  let pb: TestPocketBase;
  let admin: any;
  let bram: any;
  let clara: any;
  let adminToken: string;
  let bramToken: string;

  beforeAll(async () => {
    pb = await startTestPocketBase();
    admin = await pb.seedMember({
      email: "admin@example.com",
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

    adminToken = (await pb.authMember("admin@example.com", "Password123!")).token;
    bramToken = (await pb.authMember("bram@example.com", "Password123!")).token;
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("only admins can create, update, and delete settlements; validates non-zero integer amount_cents and auto-sets created_by", async () => {
    // Unauthenticated cannot create settlements
    const unauthCreate = await pb.api("/api/collections/settlements/records", {
      method: "POST",
      body: {
        member: bram.id,
        amount_cents: 500,
        date: "2026-12-03",
        note: "Beginsaldo",
      },
    });
    expect([400, 401, 403]).toContain(unauthCreate.status);

    // Regular member cannot create a settlement
    const memberCreate = await pb.api("/api/collections/settlements/records", {
      method: "POST",
      token: bramToken,
      body: {
        member: bram.id,
        amount_cents: 500,
        date: "2026-12-03",
        note: "Zelf bijgeboekt",
      },
    });
    expect([400, 403]).toContain(memberCreate.status);

    // Admin cannot create a settlement with amount_cents = 0
    const zeroAmount = await pb.api("/api/collections/settlements/records", {
      method: "POST",
      token: adminToken,
      body: {
        member: bram.id,
        amount_cents: 0,
        date: "2026-12-03",
        note: "Nul euro",
      },
    });
    expect(zeroAmount.status).toBe(400);

    // Admin cannot create a settlement with non-integer amount_cents
    const floatAmount = await pb.api("/api/collections/settlements/records", {
      method: "POST",
      token: adminToken,
      body: {
        member: bram.id,
        amount_cents: 12.5,
        date: "2026-12-03",
        note: "Decimaal",
      },
    });
    expect(floatAmount.status).toBe(400);

    // Admin creates a positive settlement (attempting to spoof created_by is overridden)
    const createPos = await pb.api("/api/collections/settlements/records", {
      method: "POST",
      token: adminToken,
      body: {
        member: bram.id,
        amount_cents: 1250,
        date: "2026-12-03",
        note: "Beginsaldo",
        created_by: bram.id,
      },
    });
    expect(createPos.status).toBe(200);
    expect(createPos.data.member).toBe(bram.id);
    expect(createPos.data.amount_cents).toBe(1250);
    expect(createPos.data.note).toBe("Beginsaldo");
    expect(createPos.data.created_by).toBe(admin.id);

    // Admin creates a negative settlement
    const createNeg = await pb.api("/api/collections/settlements/records", {
      method: "POST",
      token: adminToken,
      body: {
        member: clara.id,
        amount_cents: -750,
        date: "2026-12-04",
        note: "Correctie uitdiensttreding",
      },
    });
    expect(createNeg.status).toBe(200);
    expect(createNeg.data.amount_cents).toBe(-750);
    expect(createNeg.data.created_by).toBe(admin.id);

    // Unauthenticated visitors cannot read existing settlements
    const unauthList = await pb.api("/api/collections/settlements/records");
    expect(unauthList.status).toBe(200);
    expect(unauthList.data.items).toEqual([]);

    const unauthView = await pb.api(
      `/api/collections/settlements/records/${createPos.data.id}`
    );
    expect([401, 403, 404]).toContain(unauthView.status);

    // Regular member CAN list and view settlements
    const memberList = await pb.api("/api/collections/settlements/records", {
      token: bramToken,
    });
    expect(memberList.status).toBe(200);
    expect(memberList.data.items).toHaveLength(2);

    // Regular member CANNOT update or delete a settlement
    const memberUpdate = await pb.api(
      `/api/collections/settlements/records/${createPos.data.id}`,
      {
        method: "PATCH",
        token: bramToken,
        body: { amount_cents: 9999 },
      }
    );
    expect([403, 404]).toContain(memberUpdate.status);

    const memberDelete = await pb.api(
      `/api/collections/settlements/records/${createPos.data.id}`,
      {
        method: "DELETE",
        token: bramToken,
      }
    );
    expect([403, 404]).toContain(memberDelete.status);

    // Admin cannot update amount_cents to 0
    const adminZeroUpdate = await pb.api(
      `/api/collections/settlements/records/${createPos.data.id}`,
      {
        method: "PATCH",
        token: adminToken,
        body: { amount_cents: 0 },
      }
    );
    expect(adminZeroUpdate.status).toBe(400);

    // Admin CAN update a settlement and created_by stays intact
    const adminUpdate = await pb.api(
      `/api/collections/settlements/records/${createPos.data.id}`,
      {
        method: "PATCH",
        token: adminToken,
        body: { amount_cents: 1500, note: "Aangepast beginsaldo", created_by: bram.id },
      }
    );
    expect(adminUpdate.status).toBe(200);
    expect(adminUpdate.data.amount_cents).toBe(1500);
    expect(adminUpdate.data.note).toBe("Aangepast beginsaldo");
    expect(adminUpdate.data.created_by).toBe(admin.id);

    // Admin CAN delete settlements
    const delPos = await pb.api(
      `/api/collections/settlements/records/${createPos.data.id}`,
      { method: "DELETE", token: adminToken }
    );
    expect(delPos.status).toBe(204);

    const delNeg = await pb.api(
      `/api/collections/settlements/records/${createNeg.data.id}`,
      { method: "DELETE", token: adminToken }
    );
    expect(delNeg.status).toBe(204);
  });

  test("settlements adjust member_balances alongside receipts, revert on delete, and broadcast SSE events", async () => {
    const freshPb = await startTestPocketBase();
    try {
      const mAdmin = await freshPb.seedMember({
        email: "adm@example.com",
        password: "Password123!",
        name: "Anna",
        role: "admin",
      });
      const mBram = await freshPb.seedMember({
        email: "bram@example.com",
        password: "Password123!",
        name: "Bram",
        role: "member",
      });
      const token = (await freshPb.authMember("adm@example.com", "Password123!")).token;

      // Record two receipts first:
      // 1) Anna pays €13,00 total (€3,00 fruit -> €10,00 derived lunch) for Anna & Bram -> Anna +500, Bram -500
      // 2) Bram pays €6,00 for Anna & Bram -> Anna +200, Bram -200
      const r1 = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token,
        body: {
          date: "2026-12-01",
          payer: mAdmin.id,
          total_cents: 1300,
          fruit_cents: 300,
          participants: [mAdmin.id, mBram.id],
        },
      });
      expect(r1.status).toBe(201);

      const r2 = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token,
        body: {
          date: "2026-12-02",
          payer: mBram.id,
          total_cents: 600,
          fruit_cents: 0,
          participants: [mAdmin.id, mBram.id],
        },
      });
      expect(r2.status).toBe(201);

      // Subscribe to SSE on settlements before creating them
      const controller = new AbortController();
      const sseRes = await fetch(`${freshPb.baseUrl}/api/realtime`, {
        signal: controller.signal,
      });
      expect(sseRes.status).toBe(200);
      const reader = sseRes.body!.getReader();
      const decoder = new TextDecoder();
      let buffer = "";
      let clientId = "";
      let receivedSettlementEvent = false;

      const readUntil = async (predicate: () => boolean, timeoutMs = 4000) => {
        const deadline = Date.now() + timeoutMs;
        while (!predicate() && Date.now() < deadline) {
          const { value, done } = await reader.read();
          if (done) break;
          buffer += decoder.decode(value, { stream: true });
          const frames = buffer.split("\n\n");
          buffer = frames.pop() ?? "";
          for (const frame of frames) {
            if (frame.includes("event:PB_CONNECT")) {
              const dataLine = frame.split("\n").find((l) => l.startsWith("data:"));
              if (dataLine) {
                clientId = JSON.parse(dataLine.slice("data:".length)).clientId;
              }
            }
            if (frame.includes("event:settlements")) {
              receivedSettlementEvent = true;
            }
          }
        }
      };

      await readUntil(() => clientId !== "");
      const subRes = await freshPb.api("/api/realtime", {
        method: "POST",
        token,
        body: { clientId, subscriptions: ["settlements"] },
      });
      expect(subRes.status).toBe(204);

      // Two settlements for Bram (+500 opening balance, +200 correction = +700)
      // and one negative settlement for Anna (-200 payout)
      const s1 = await freshPb.api("/api/collections/settlements/records", {
        method: "POST",
        token,
        body: {
          member: mBram.id,
          amount_cents: 500,
          date: "2026-12-03",
          note: "Beginsaldo",
        },
      });
      expect(s1.status).toBe(200);

      await readUntil(() => receivedSettlementEvent);
      controller.abort();
      expect(receivedSettlementEvent).toBe(true);

      const s2 = await freshPb.api("/api/collections/settlements/records", {
        method: "POST",
        token,
        body: {
          member: mBram.id,
          amount_cents: 200,
          date: "2026-12-04",
          note: "Extra vereffening",
        },
      });
      expect(s2.status).toBe(200);

      const s3 = await freshPb.api("/api/collections/settlements/records", {
        method: "POST",
        token,
        body: {
          member: mAdmin.id,
          amount_cents: -200,
          date: "2026-12-04",
          note: "Uitbetaald",
        },
      });
      expect(s3.status).toBe(200);

      // Expected balances:
      // Anna: +200 (receipts) - 200 (settlement) = 0
      // Bram: -200 (receipts) + 500 + 200 (settlements) = +500
      const balances1 = await freshPb.api(
        "/api/collections/member_balances/records?sort=balance_cents,name",
        { token }
      );
      expect(balances1.status).toBe(200);
      expect(balances1.data.items.map((m: any) => [m.name, m.balance_cents])).toEqual([
        ["Anna", 0],
        ["Bram", 500],
      ]);

      // Delete s1 (+500 for Bram) -> Bram should drop back to 0
      const delS1 = await freshPb.api(
        `/api/collections/settlements/records/${s1.data.id}`,
        { method: "DELETE", token }
      );
      expect(delS1.status).toBe(204);

      const balances2 = await freshPb.api(
        "/api/collections/member_balances/records?sort=balance_cents,name",
        { token }
      );
      expect(balances2.status).toBe(200);
      expect(balances2.data.items.map((m: any) => [m.name, m.balance_cents])).toEqual([
        ["Anna", 0],
        ["Bram", 0],
      ]);
    } finally {
      await freshPb.stop();
    }
  });

  test("admin manages members and archiving rejects new receipts while preserving historical receipts, balances, and offboarding settlements", async () => {
    const freshPb = await startTestPocketBase();
    try {
      const mAdmin = await freshPb.seedMember({
        email: "beheer@example.com",
        password: "Password123!",
        name: "Anna Admin",
        role: "admin",
      });
      const mRegular = await freshPb.seedMember({
        email: "lid@example.com",
        password: "Password123!",
        name: "Bram Bakker",
        role: "member",
      });

      const aToken = (await freshPb.authMember("beheer@example.com", "Password123!")).token;
      const mToken = (await freshPb.authMember("lid@example.com", "Password123!")).token;

      // Non-admin cannot create a member
      const nonAdminCreate = await freshPb.api("/api/collections/users/records", {
        method: "POST",
        token: mToken,
        body: {
          email: "nieuw@example.com",
          emailVisibility: true,
          password: "Password123!",
          passwordConfirm: "Password123!",
          name: "Nieuw Lid",
          role: "member",
        },
      });
      expect([400, 403]).toContain(nonAdminCreate.status);

      // Admin creates a new member
      const createRes = await freshPb.api("/api/collections/users/records", {
        method: "POST",
        token: aToken,
        body: {
          email: "daan@example.com",
          emailVisibility: true,
          password: "Password123!",
          passwordConfirm: "Password123!",
          name: "Daan de Vries",
          role: "member",
          archived: false,
        },
      });
      expect(createRes.status).toBe(200);
      const daan = createRes.data;
      expect(daan.role).toBe("member");
      expect(daan.archived).toBe(false);

      // Non-admin cannot toggle Daan's role or archive Daan
      const nonAdminPatch = await freshPb.api(`/api/collections/users/records/${daan.id}`, {
        method: "PATCH",
        token: mToken,
        body: { role: "admin", archived: true },
      });
      expect([403, 404]).toContain(nonAdminPatch.status);

      // Admin toggles Daan to admin and back to member
      const promoteRes = await freshPb.api(`/api/collections/users/records/${daan.id}`, {
        method: "PATCH",
        token: aToken,
        body: { role: "admin" },
      });
      expect(promoteRes.status).toBe(200);
      expect(promoteRes.data.role).toBe("admin");

      const demoteRes = await freshPb.api(`/api/collections/users/records/${daan.id}`, {
        method: "PATCH",
        token: aToken,
        body: { role: "member" },
      });
      expect(demoteRes.status).toBe(200);
      expect(demoteRes.data.role).toBe("member");

      // Record a receipt where Daan pays €12,50 total (€2,50 fruit -> €10,00 derived lunch) for Daan and Bram (+500 Daan, -500 Bram)
      const receiptRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: mToken,
        body: {
          date: "2026-12-02",
          payer: daan.id,
          total_cents: 1250,
          fruit_cents: 250,
          participants: [daan.id, mRegular.id],
        },
      });
      expect(receiptRes.status).toBe(201);
      const receiptId = receiptRes.data.receipt.id;

      // Admin archives Daan
      const archiveRes = await freshPb.api(`/api/collections/users/records/${daan.id}`, {
        method: "PATCH",
        token: aToken,
        body: { archived: true },
      });
      expect(archiveRes.status).toBe(200);
      expect(archiveRes.data.archived).toBe(true);

      // New receipt with archived Daan as payer is rejected
      const archivedPayerRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: aToken,
        body: {
          date: "2026-12-03",
          payer: daan.id,
          total_cents: 500,
          participants: [mRegular.id],
        },
      });
      expect(archivedPayerRes.status).toBe(400);

      // New receipt with archived Daan as participant is rejected
      const archivedParticipantRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: aToken,
        body: {
          date: "2026-12-03",
          payer: mAdmin.id,
          total_cents: 500,
          participants: [mAdmin.id, daan.id],
        },
      });
      expect(archivedParticipantRes.status).toBe(400);

      // Historical receipt and participants remain intact
      const histReceipt = await freshPb.api(`/api/collections/receipts/records/${receiptId}`, {
        token: mToken,
      });
      expect(histReceipt.status).toBe(200);
      expect(histReceipt.data.payer).toBe(daan.id);
      expect(histReceipt.data.total_cents).toBe(1250);
      expect(histReceipt.data.lunch_cents).toBeUndefined();
      expect(histReceipt.data.fruit_cents).toBe(250);

      // Active member_balances excludes Daan, full member_balances preserves Daan (+500)
      const activeBalances = await freshPb.api(
        "/api/collections/member_balances/records?filter=(archived=false)",
        { token: mToken }
      );
      expect(activeBalances.data.items.map((m: any) => m.id)).not.toContain(daan.id);

      const allBalances = await freshPb.api("/api/collections/member_balances/records", {
        token: mToken,
      });
      const daanBalance = allBalances.data.items.find((m: any) => m.id === daan.id);
      expect(daanBalance).toBeTruthy();
      expect(daanBalance.archived).toBe(true);
      expect(daanBalance.balance_cents).toBe(500);

      // Admin can record an offboarding settlement (-500) for archived Daan to clear balance to 0
      const settleDaan = await freshPb.api("/api/collections/settlements/records", {
        method: "POST",
        token: aToken,
        body: {
          member: daan.id,
          amount_cents: -500,
          date: "2026-12-03",
          note: "Uitdiensttreding vereffend",
        },
      });
      expect(settleDaan.status).toBe(200);

      const afterSettlement = await freshPb.api("/api/collections/member_balances/records", {
        token: mToken,
      });
      expect(afterSettlement.data.items.find((m: any) => m.id === daan.id).balance_cents).toBe(0);

      // Unarchiving restores Daan to active list and allows new receipts again
      const unarchiveRes = await freshPb.api(`/api/collections/users/records/${daan.id}`, {
        method: "PATCH",
        token: aToken,
        body: { archived: false },
      });
      expect(unarchiveRes.status).toBe(200);
      expect(unarchiveRes.data.archived).toBe(false);

      const activeAfterRestore = await freshPb.api(
        "/api/collections/member_balances/records?filter=(archived=false)",
        { token: mToken }
      );
      expect(activeAfterRestore.data.items.map((m: any) => m.id)).toContain(daan.id);

      const receiptAfterRestore = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token: mToken,
        body: {
          date: "2026-12-04",
          payer: daan.id,
          total_cents: 400,
          participants: [daan.id, mRegular.id],
        },
      });
      expect(receiptAfterRestore.status).toBe(201);
    } finally {
      await freshPb.stop();
    }
  });
});
