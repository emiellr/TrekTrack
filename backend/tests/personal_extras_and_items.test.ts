import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

describe("Personal Extras and Receipt Items", () => {
  let pb: TestPocketBase;
  let anna: any;
  let bram: any;
  let clara: any;
  let archivedMember: any;
  let annaToken: string;
  let bramToken: string;
  let sortedIds: string[];

  beforeAll(async () => {
    pb = await startTestPocketBase();
    anna = await pb.seedMember({
      email: "anna@example.com",
      password: "Password123!",
      name: "Anna",
      role: "admin",
    });
    bram = await pb.seedMember({
      email: "bram@example.com",
      password: "Password123!",
      name: "Bram",
      role: "member",
    });
    clara = await pb.seedMember({
      email: "clara@example.com",
      password: "Password123!",
      name: "Clara",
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
    sortedIds = [anna.id, bram.id, clara.id].sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("splits Shared Pool deterministically after subtracting Personal Extras and preserves zero-sum Lunch Balances", async () => {
    const freshPb = await startTestPocketBase();
    try {
      const m1 = await freshPb.seedMember({
        email: "m1@example.com",
        password: "Password123!",
        name: "Alpha",
        role: "member",
      });
      const m2 = await freshPb.seedMember({
        email: "m2@example.com",
        password: "Password123!",
        name: "Beta",
        role: "member",
      });
      const m3 = await freshPb.seedMember({
        email: "m3@example.com",
        password: "Password123!",
        name: "Gamma",
        role: "member",
      });
      const token = (await freshPb.authMember("m1@example.com", "Password123!")).token;
      const [s0, s1, s2] = [m1.id, m2.id, m3.id].sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));

      // €18,50 total including €3,50 fruit -> €15,00 derived lunch (1500 cents); s1 has €3,00 extra, s2 has €1,00 extra.
      // Shared Pool = 1500 - 400 = 1100 cents -> 367, 367, 366.
      // Shares: s0 = 367, s1 = 667, s2 = 466 (sum = 1500).
      // Payer is s0 -> net balances: s0 = +1133, s1 = -667, s2 = -466.
      const res = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token,
        body: {
          date: "2026-12-03",
          payer: s0,
          total_cents: 1850,
          fruit_cents: 350,
          participants: [
            { member: s2, personal_extra_cents: 100 },
            { member: s0, personal_extra_cents: 0 },
            { member: s1, personal_extra_cents: 300 },
          ],
        },
      });

      expect(res.status).toBe(201);
      expect(
        res.data.participants.map((p: any) => [p.member, p.personal_extra_cents, p.share_cents])
      ).toEqual([
        [s0, 0, 367],
        [s1, 300, 667],
        [s2, 100, 466],
      ]);

      // Also verify personal_extras equal to full derived Lunch Total (Shared Pool = 0) works via personal_extras map
      const res2 = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token,
        body: {
          date: "2026-12-04",
          payer: s1,
          total_cents: 1000,
          fruit_cents: 0,
          participants: [s0, s1, s2],
          personal_extras: {
            [s0]: 600,
            [s1]: 400,
          },
        },
      });
      expect(res2.status).toBe(201);
      expect(
        res2.data.participants.map((p: any) => [p.member, p.personal_extra_cents, p.share_cents])
      ).toEqual([
        [s0, 600, 600],
        [s1, 400, 400],
        [s2, 0, 0],
      ]);

      const balancesRes = await freshPb.api(
        "/api/collections/member_balances/records?filter=(archived=false)",
        { token }
      );
      expect(balancesRes.status).toBe(200);
      const byId = new Map<string, number>(
        balancesRes.data.items.map((m: any) => [m.id, m.balance_cents])
      );

      // Combined expected balances:
      // s0: +1133 - 600 = +533
      // s1: -667 + 1000 - 400 = -67
      // s2: -466 - 0 = -466
      // Sum: 533 - 67 - 466 = 0
      expect(byId.get(s0)).toBe(533);
      expect(byId.get(s1)).toBe(-67);
      expect(byId.get(s2)).toBe(-466);
      const total = Array.from(byId.values()).reduce((acc, v) => acc + v, 0);
      expect(total).toBe(0);
    } finally {
      await freshPb.stop();
    }
  });

  test("rejects negative, non-participant, and exceeding Personal Extras without changing balances", async () => {
    const [s0, s1, s2] = sortedIds;

    // 1. Negative inline personal_extra_cents
    const negInline = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: s0,
        total_cents: 1000,
        participants: [
          { member: s0, personal_extra_cents: -50 },
          { member: s1, personal_extra_cents: 0 },
        ],
      },
    });
    expect(negInline.status).toBe(400);

    // 2. Non-integer personal_extra_cents
    const floatExtra = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: s0,
        total_cents: 1000,
        participants: [{ member: s0, personal_extra_cents: 12.5 }],
      },
    });
    expect(floatExtra.status).toBe(400);

    // 3. Sum of Personal Extras exceeds derived Lunch Total (lunch-only)
    const exceedsLunch = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: s0,
        total_cents: 1000,
        participants: [
          { member: s0, personal_extra_cents: 600 },
          { member: s1, personal_extra_cents: 500 },
        ],
      },
    });
    expect(exceedsLunch.status).toBe(400);

    // 3b. Sum of Personal Extras (€9,00) exceeds derived Lunch Total (€8,00 = €10,00 total - €2,00 fruit)
    // even though €9,00 <= €10,00 Receipt Total
    const exceedsDerivedLunch = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: s0,
        total_cents: 1000,
        fruit_cents: 200,
        participants: [
          { member: s0, personal_extra_cents: 500 },
          { member: s1, personal_extra_cents: 400 },
        ],
      },
    });
    expect(exceedsDerivedLunch.status).toBe(400);

    // 4. Personal Extra assigned to a non-Participant via personal_extras map
    const nonParticipantMap = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: s0,
        total_cents: 1000,
        participants: [s0, s1],
        personal_extras: {
          [s2]: 200,
        },
      },
    });
    expect(nonParticipantMap.status).toBe(400);

    // 5. Personal Extra assigned to a non-Participant via personal_extras array
    const nonParticipantArr = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: s0,
        total_cents: 1000,
        participants: [s0, s1],
        personal_extras: [{ member: s2, amount_cents: 200 }],
      },
    });
    expect(nonParticipantArr.status).toBe(400);

    // 6. Negative Personal Extra in personal_extras map
    const negMap = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: s0,
        total_cents: 1000,
        participants: [s0, s1],
        personal_extras: { [s0]: -100 },
      },
    });
    expect(negMap.status).toBe(400);

    // 7. Fruit-only receipt (total_cents == fruit_cents) with Personal Extra rejected
    const fruitOnlyWithExtra = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: s0,
        total_cents: 500,
        fruit_cents: 500,
        participants: [{ member: s0, personal_extra_cents: 100 }],
      },
    });
    expect(fruitOnlyWithExtra.status).toBe(400);

    // Balances must still be untouched at 0
    const balancesRes = await pb.api(
      "/api/collections/member_balances/records?filter=(archived=false)",
      { token: annaToken }
    );
    expect(balancesRes.status).toBe(200);
    for (const m of balancesRes.data.items) {
      expect(m.balance_cents).toBe(0);
    }
  });

  test("persists optional Receipt Items (lunch, fruit, other, optional assigned_to), guards direct writes, and cascades on receipt delete", async () => {
    const createRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 1700,
        fruit_cents: 450,
        participants: [
          { member: anna.id, personal_extra_cents: 250 },
          { member: bram.id, personal_extra_cents: 0 },
        ],
        items: [
          {
            name: "Volkoren brood",
            amount_cents: 249,
            quantity: 2,
            category: "lunch",
          },
          {
            name: "Sushi bakje",
            amount_cents: 250,
            category: "lunch",
            assigned_to: anna.id,
          },
          {
            name: "Bananen tros",
            amount_cents: 450,
            quantity: 1,
            category: "fruit",
          },
          {
            name: "Statiegeld",
            amount_cents: 15,
            quantity: 1,
            category: "other",
          },
        ],
      },
    });

    expect(createRes.status).toBe(201);
    const receiptId = createRes.data.receipt.id;
    expect(createRes.data.items).toHaveLength(4);
    expect(
      createRes.data.items.map((item: any) => ({
        name: item.name,
        amount_cents: item.amount_cents,
        quantity: item.quantity,
        category: item.category,
        assigned_to: item.assigned_to,
      }))
    ).toEqual([
      { name: "Volkoren brood", amount_cents: 249, quantity: 2, category: "lunch", assigned_to: "" },
      { name: "Sushi bakje", amount_cents: 250, quantity: 1, category: "lunch", assigned_to: anna.id },
      { name: "Bananen tros", amount_cents: 450, quantity: 1, category: "fruit", assigned_to: "" },
      { name: "Statiegeld", amount_cents: 15, quantity: 1, category: "other", assigned_to: "" },
    ]);

    // Authenticated member can query persisted receipt_items
    const listRes = await pb.api(
      `/api/collections/receipt_items/records?filter=(receipt='${receiptId}')`,
      { token: bramToken }
    );
    expect(listRes.status).toBe(200);
    expect(listRes.data.items).toHaveLength(4);

    // Unauthenticated visitor sees no receipt_items
    const unauthList = await pb.api(
      `/api/collections/receipt_items/records?filter=(receipt='${receiptId}')`
    );
    expect(unauthList.status).toBe(200);
    expect(unauthList.data.items).toEqual([]);

    // Direct write to receipt_items as regular member is blocked
    const directItemRes = await pb.api("/api/collections/receipt_items/records", {
      method: "POST",
      token: bramToken,
      body: {
        receipt: receiptId,
        name: "Bypass item",
        amount_cents: 100,
        quantity: 1,
        category: "lunch",
      },
    });
    expect(directItemRes.status).toBe(403);

    // Deleting the receipt as superuser cascades to delete its receipt_items
    const suToken = await pb.superuserToken();
    const delRes = await pb.api(`/api/collections/receipts/records/${receiptId}`, {
      method: "DELETE",
      token: suToken,
    });
    expect(delRes.status).toBe(204);

    const afterDelList = await pb.api(
      `/api/collections/receipt_items/records?filter=(receipt='${receiptId}')`,
      { token: bramToken }
    );
    expect(afterDelList.status).toBe(200);
    expect(afterDelList.data.items).toEqual([]);
  });

  test("rejects invalid Receipt Items atomically without persisting an orphan Receipt", async () => {
    const beforeReceipts = await pb.api("/api/collections/receipts/records", { token: annaToken });
    const countBefore = beforeReceipts.data.totalItems;

    // 1. Blank item name
    const blankName = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 500,
        participants: [anna.id],
        items: [{ name: "   ", amount_cents: 500, quantity: 1, category: "lunch" }],
      },
    });
    expect(blankName.status).toBe(400);

    // 2. Negative amount_cents
    const negAmount = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 500,
        participants: [anna.id],
        items: [{ name: "Kaas", amount_cents: -10, quantity: 1, category: "lunch" }],
      },
    });
    expect(negAmount.status).toBe(400);

    // 3. Invalid quantity (0)
    const zeroQty = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 500,
        participants: [anna.id],
        items: [{ name: "Kaas", amount_cents: 250, quantity: 0, category: "lunch" }],
      },
    });
    expect(zeroQty.status).toBe(400);

    // 4. Invalid category
    const badCategory = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 500,
        participants: [anna.id],
        items: [{ name: "Kaas", amount_cents: 250, quantity: 1, category: "snacks" }],
      },
    });
    expect(badCategory.status).toBe(400);

    // 5. Archived assigned_to member
    const archivedAssigned = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 500,
        participants: [anna.id],
        items: [
          {
            name: "Broodje",
            amount_cents: 250,
            quantity: 1,
            category: "lunch",
            assigned_to: archivedMember.id,
          },
        ],
      },
    });
    expect(archivedAssigned.status).toBe(400);

    // 6. Non-existent assigned_to member
    const missingAssigned = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 500,
        participants: [anna.id],
        items: [
          {
            name: "Broodje",
            amount_cents: 250,
            quantity: 1,
            category: "lunch",
            assigned_to: "nonexistent99999",
          },
        ],
      },
    });
    expect(missingAssigned.status).toBe(400);

    const afterReceipts = await pb.api("/api/collections/receipts/records", { token: annaToken });
    expect(afterReceipts.data.totalItems).toBe(countBefore);
  });

  test("enforces unique-when-set external_id and supports manual, ocr, and ah_api sources", async () => {
    // 1. Multiple receipts with empty or omitted external_id are allowed
    const empty1 = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 400,
        participants: [anna.id, bram.id],
      },
    });
    expect(empty1.status).toBe(201);
    expect(empty1.data.receipt.source).toBe("manual");
    expect(empty1.data.receipt.external_id).toBe("");

    const empty2 = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: bram.id,
        total_cents: 400,
        external_id: "",
        participants: [anna.id, bram.id],
      },
    });
    expect(empty2.status).toBe(201);
    expect(empty2.data.receipt.external_id).toBe("");

    // 2. ah_api and ocr sources with distinct external_id values succeed
    const ah1 = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 600,
        source: "ah_api",
        external_id: "ah-2026-12-03-001",
        participants: [anna.id, bram.id],
      },
    });
    expect(ah1.status).toBe(201);
    expect(ah1.data.receipt.source).toBe("ah_api");
    expect(ah1.data.receipt.external_id).toBe("ah-2026-12-03-001");

    const ocr1 = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: clara.id,
        total_cents: 600,
        source: "ocr",
        external_id: "ocr-2026-12-03-001",
        participants: [anna.id, clara.id],
      },
    });
    expect(ocr1.status).toBe(201);
    expect(ocr1.data.receipt.source).toBe("ocr");
    expect(ocr1.data.receipt.external_id).toBe("ocr-2026-12-03-001");

    // 3. Duplicate non-empty external_id is rejected cleanly with 400
    const dupExternalId = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-04",
        payer: anna.id,
        total_cents: 600,
        source: "ah_api",
        external_id: " ah-2026-12-03-001 ",
        participants: [anna.id, bram.id],
      },
    });
    expect(dupExternalId.status).toBe(400);
    expect(String(dupExternalId.data?.message || "")).toContain("external_id");

    // 4. Invalid source is rejected with 400
    const badSource = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-04",
        payer: anna.id,
        total_cents: 600,
        source: "email",
        participants: [anna.id],
      },
    });
    expect(badSource.status).toBe(400);
  });
});
