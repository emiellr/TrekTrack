import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

describe("Equal-split receipts and live member balances", () => {
  let pb: TestPocketBase;
  let anna: any;
  let bram: any;
  let clara: any;
  let archivedMember: any;
  let annaToken: string;
  let bramToken: string;

  beforeAll(async () => {
    pb = await startTestPocketBase();
    anna = await pb.seedMember({
      email: "anna@mett.nl",
      password: "Password123!",
      name: "Anna",
      role: "admin",
    });
    bram = await pb.seedMember({
      email: "bram@mett.nl",
      password: "Password123!",
      name: "Bram",
      role: "member",
    });
    clara = await pb.seedMember({
      email: "clara@mett.nl",
      password: "Password123!",
      name: "Clara",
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
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("member can record an equal-split receipt on behalf of another payer and member_balances updates zero-sum sorted ascending", async () => {
    // Bram records a €12,00 lunch receipt paid by Anna, split across Anna, Bram, Clara (€4,00 each)
    const createRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 1200,
        fruit_cents: 0,
        note: "Broodjes en beleg",
        participants: [anna.id, bram.id, clara.id],
      },
    });

    expect(createRes.status).toBe(201);
    expect(createRes.data.receipt.payer).toBe(anna.id);
    expect(createRes.data.receipt.lunch_cents).toBe(1200);
    expect(createRes.data.receipt.fruit_cents).toBe(0);
    expect(createRes.data.receipt.fruit_status).toBe("open");
    expect(createRes.data.receipt.source).toBe("manual");
    expect(createRes.data.receipt.note).toBe("Broodjes en beleg");
    expect(createRes.data.receipt.created_by).toBe(bram.id);
    expect(createRes.data.receipt.updated_by).toBe(bram.id);
    expect(createRes.data.participants).toHaveLength(3);
    for (const p of createRes.data.participants) {
      expect(p.share_cents).toBe(400);
      expect(p.personal_extra_cents).toBe(0);
    }

    // Check member_balances sorted ascending by balance_cents,name
    const balancesRes = await pb.api(
      "/api/collections/member_balances/records?filter=(archived=false)&sort=balance_cents,name",
      { token: annaToken }
    );
    expect(balancesRes.status).toBe(200);
    const items = balancesRes.data.items;
    expect(items.map((m: any) => [m.name, m.balance_cents])).toEqual([
      ["Bram", -400],
      ["Clara", -400],
      ["Anna", 800],
    ]);

    // Zero-sum invariant
    const totalBalance = items.reduce((sum: number, m: any) => sum + m.balance_cents, 0);
    expect(totalBalance).toBe(0);
  });

  test("distributes rounding remainders deterministically by member ID ascending (€10,00 / 3) and excludes fruit_cents from Lunch Balance", async () => {
    // Use a fresh PocketBase instance so balances start cleanly at 0
    const freshPb = await startTestPocketBase();
    try {
      const mA = await freshPb.seedMember({
        email: "a@mett.nl",
        password: "Password123!",
        name: "Alpha",
        role: "member",
      });
      const mB = await freshPb.seedMember({
        email: "b@mett.nl",
        password: "Password123!",
        name: "Beta",
        role: "member",
      });
      const mC = await freshPb.seedMember({
        email: "c@mett.nl",
        password: "Password123!",
        name: "Gamma",
        role: "member",
      });
      const token = (await freshPb.authMember("a@mett.nl", "Password123!")).token;

      // Sort IDs ascending to know the exact deterministic order
      const sortedIds = [mA.id, mB.id, mC.id].sort((x, y) => (x < y ? -1 : x > y ? 1 : 0));
      // Send participants intentionally in reverse order to verify deterministic sorting by ID
      const reversedIds = [...sortedIds].reverse();

      const res1 = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token,
        body: {
          date: "2026-12-03",
          payer: sortedIds[2], // last member pays €10,00 lunch + €7,50 fruit
          lunch_cents: 1000,
          fruit_cents: 750,
          note: "Lunch + kantoorfruit",
          participants: reversedIds,
        },
      });

      expect(res1.status).toBe(201);
      expect(res1.data.receipt.fruit_cents).toBe(750);
      expect(res1.data.participants.map((p: any) => [p.member, p.share_cents])).toEqual([
        [sortedIds[0], 334],
        [sortedIds[1], 333],
        [sortedIds[2], 333],
      ]);

      // Add a second receipt (with €10,01 across 3 -> 334, 334, 333) paid by sortedIds[0]
      // to also verify multi-receipt SQL aggregation without Cartesian multiplication!
      const res2 = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token,
        body: {
          date: "2026-12-04",
          payer: sortedIds[0],
          lunch_cents: 1001,
          fruit_cents: 500,
          participants: [sortedIds[1], sortedIds[0], sortedIds[2]],
        },
      });
      expect(res2.status).toBe(201);
      expect(res2.data.participants.map((p: any) => [p.member, p.share_cents])).toEqual([
        [sortedIds[0], 334],
        [sortedIds[1], 334],
        [sortedIds[2], 333],
      ]);

      const balancesRes = await freshPb.api(
        "/api/collections/member_balances/records?filter=(archived=false)&sort=balance_cents,name",
        { token }
      );
      expect(balancesRes.status).toBe(200);
      const byId = new Map<string, number>(
        balancesRes.data.items.map((m: any) => [m.id, m.balance_cents])
      );

      // Expected balances (fruit_cents 750 and 500 completely excluded):
      // sortedIds[0]: paid 1001, shares 334 + 334 = 668 -> +333
      // sortedIds[1]: paid 0,    shares 333 + 334 = 667 -> -667
      // sortedIds[2]: paid 1000, shares 333 + 333 = 666 -> +334
      expect(byId.get(sortedIds[0])).toBe(333);
      expect(byId.get(sortedIds[1])).toBe(-667);
      expect(byId.get(sortedIds[2])).toBe(334);

      // Zero-sum invariant: 333 - 667 + 334 == 0
      const sum = Array.from(byId.values()).reduce((acc, v) => acc + v, 0);
      expect(sum).toBe(0);

      // Sorted ascending by balance_cents
      const sortedBalances = balancesRes.data.items.map((m: any) => m.balance_cents);
      expect(sortedBalances).toEqual([-667, 333, 334]);
    } finally {
      await freshPb.stop();
    }
  });

  test("rejects invalid inputs, archived or missing members, duplicates, and direct collection bypasses", async () => {
    // 1. Unauthenticated request rejected
    const unauth = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 500,
        participants: [anna.id],
      },
    });
    expect(unauth.status).toBe(401);

    // 2. Negative lunch_cents rejected
    const negLunch = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: -100,
        participants: [anna.id],
      },
    });
    expect(negLunch.status).toBe(400);

    // 3. Negative fruit_cents rejected
    const negFruit = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 500,
        fruit_cents: -50,
        participants: [anna.id],
      },
    });
    expect(negFruit.status).toBe(400);

    // 4. Non-integer (float) lunch_cents rejected
    const floatLunch = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 12.5,
        participants: [anna.id],
      },
    });
    expect(floatLunch.status).toBe(400);

    // 5. lunch_cents > 0 with zero participants rejected
    const zeroParticipants = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 500,
        participants: [],
      },
    });
    expect(zeroParticipants.status).toBe(400);

    // 6. Both lunch_cents and fruit_cents = 0 rejected
    const zeroTotals = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 0,
        fruit_cents: 0,
        participants: [anna.id],
      },
    });
    expect(zeroTotals.status).toBe(400);

    // 7. Duplicate participants rejected
    const dupParticipants = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 500,
        participants: [anna.id, anna.id],
      },
    });
    expect(dupParticipants.status).toBe(400);

    // 8. Archived payer rejected
    const archivedPayer = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: archivedMember.id,
        lunch_cents: 500,
        participants: [anna.id],
      },
    });
    expect(archivedPayer.status).toBe(400);

    // 9. Archived participant rejected
    const archivedParticipant = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 500,
        participants: [anna.id, archivedMember.id],
      },
    });
    expect(archivedParticipant.status).toBe(400);

    // 10. Non-existent payer rejected
    const missingPayer = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: "nonexistent12345",
        lunch_cents: 500,
        participants: [anna.id],
      },
    });
    expect(missingPayer.status).toBe(400);

    // 11. Non-existent participant rejected
    const missingParticipant = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 500,
        participants: [anna.id, "nonexistent12345"],
      },
    });
    expect(missingParticipant.status).toBe(400);

    // 12. Invalid date string rejected
    const invalidDate = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "geen-datum",
        payer: anna.id,
        lunch_cents: 500,
        participants: [anna.id],
      },
    });
    expect(invalidDate.status).toBe(400);

    // 13. Non-admin cannot create receipt directly as reimbursed
    const nonAdminReimbursed = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 500,
        fruit_cents: 200,
        fruit_status: "reimbursed",
        participants: [anna.id],
      },
    });
    expect(nonAdminReimbursed.status).toBe(403);

    // 14. Direct collection writes on receipts & receipt_participants are blocked for members
    const directReceipt = await pb.api("/api/collections/receipts/records", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        lunch_cents: 500,
        fruit_cents: 0,
        fruit_status: "open",
        source: "manual",
      },
    });
    expect(directReceipt.status).toBe(403);

    const directParticipant = await pb.api("/api/collections/receipt_participants/records", {
      method: "POST",
      token: bramToken,
      body: {
        receipt: "nonexistent12345",
        member: anna.id,
        share_cents: 500,
      },
    });
    expect(directParticipant.status).toBe(403);
  });

  test("payer not in participants works zero-sum and broadcasts a realtime SSE event on receipts", async () => {
    const freshPb = await startTestPocketBase();
    try {
      const m1 = await freshPb.seedMember({
        email: "p1@mett.nl",
        password: "Password123!",
        name: "Piet",
        role: "member",
      });
      const m2 = await freshPb.seedMember({
        email: "p2@mett.nl",
        password: "Password123!",
        name: "Quinten",
        role: "member",
      });
      const m3 = await freshPb.seedMember({
        email: "p3@mett.nl",
        password: "Password123!",
        name: "Roos",
        role: "member",
      });
      const token = (await freshPb.authMember("p1@mett.nl", "Password123!")).token;

      // Open SSE connection and subscribe to receipts
      const controller = new AbortController();
      const sseRes = await fetch(`${freshPb.baseUrl}/api/realtime`, {
        signal: controller.signal,
      });
      expect(sseRes.status).toBe(200);
      const reader = sseRes.body!.getReader();
      const decoder = new TextDecoder();

      let buffer = "";
      let clientId = "";
      let receivedReceiptEvent = false;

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
                const payload = JSON.parse(dataLine.slice("data:".length));
                clientId = payload.clientId;
              }
            }
            if (frame.includes("event:receipts")) {
              receivedReceiptEvent = true;
            }
          }
        }
      };

      await readUntil(() => clientId !== "");
      expect(clientId).toBeTruthy();

      const subRes = await freshPb.api("/api/realtime", {
        method: "POST",
        token,
        body: { clientId, subscriptions: ["receipts"] },
      });
      expect(subRes.status).toBe(204);

      // m1 pays €9,00 exclusively for m2 and m3 (m1 is not a participant)
      const createRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token,
        body: {
          date: "2026-12-03",
          payer: m1.id,
          lunch_cents: 900,
          fruit_cents: 0,
          participants: [m2.id, m3.id],
        },
      });
      expect(createRes.status).toBe(201);

      await readUntil(() => receivedReceiptEvent);
      controller.abort();

      expect(receivedReceiptEvent).toBe(true);

      const balancesRes = await freshPb.api(
        "/api/collections/member_balances/records?filter=(archived=false)&sort=balance_cents,name",
        { token }
      );
      expect(balancesRes.data.items.map((m: any) => [m.name, m.balance_cents])).toEqual([
        ["Quinten", -450],
        ["Roos", -450],
        ["Piet", 900],
      ]);
    } finally {
      await freshPb.stop();
    }
  });
});
