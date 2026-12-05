import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

// Minimal valid 1x1 transparent PNG (67 bytes).
const VALID_PNG_BYTES = Uint8Array.from([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
  0x0a, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0d, 0x0a, 0x2d, 0xb4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
]);

describe("Receipt photos and fruit-only receipts", () => {
  let pb: TestPocketBase;
  let anna: any;
  let bram: any;
  let annaToken: string;
  let bramToken: string;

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

    annaToken = (await pb.authMember("anna@example.com", "Password123!")).token;
    bramToken = (await pb.authMember("bram@example.com", "Password123!")).token;
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("member can upload a receipt photo and retrieve the exact image bytes via photo_url", async () => {
    const createRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: annaToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 1250,
        fruit_cents: 450,
        participants: [anna.id, bram.id],
      },
    });
    expect(createRes.status).toBe(201);
    expect(createRes.data.receipt.photo).toBe("");
    expect(createRes.data.receipt.photo_url).toBe("");

    const receiptId = createRes.data.receipt.id;
    const form = new FormData();
    form.append("photo", new Blob([VALID_PNG_BYTES], { type: "image/png" }), "ah-bon.png");

    const uploadRes = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "POST",
      token: bramToken,
      body: form,
    });

    expect(uploadRes.status).toBe(200);
    expect(uploadRes.data.receipt.id).toBe(receiptId);
    expect(uploadRes.data.receipt.photo).toMatch(/\.png$/);
    expect(uploadRes.data.receipt.photo_url).toBe(
      `/api/files/receipts/${receiptId}/${encodeURIComponent(uploadRes.data.receipt.photo)}`
    );
    expect(uploadRes.data.receipt.updated_by).toBe(bram.id);

    // Retrieve stored file bytes directly from PocketBase file storage
    const fileRes = await fetch(`${pb.baseUrl}${uploadRes.data.receipt.photo_url}`);
    expect(fileRes.status).toBe(200);
    const downloaded = new Uint8Array(await fileRes.arrayBuffer());
    expect(Array.from(downloaded)).toEqual(Array.from(VALID_PNG_BYTES));

    // Also persisted on the receipts collection record
    const recordRes = await pb.api(`/api/collections/receipts/records/${receiptId}`, {
      token: annaToken,
    });
    expect(recordRes.status).toBe(200);
    expect(recordRes.data.photo).toBe(uploadRes.data.receipt.photo);
  });

  test("member can replace and delete a receipt photo, and invalid photo uploads are rejected", async () => {
    const createRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: bram.id,
        total_cents: 900,
        fruit_cents: 300,
        participants: [anna.id, bram.id],
      },
    });
    expect(createRes.status).toBe(201);
    const receiptId = createRes.data.receipt.id;

    // Upload first photo
    const firstForm = new FormData();
    firstForm.append("photo", new Blob([VALID_PNG_BYTES], { type: "image/png" }), "bon-1.png");
    const firstUpload = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "POST",
      token: bramToken,
      body: firstForm,
    });
    expect(firstUpload.status).toBe(200);
    const firstPhoto = firstUpload.data.receipt.photo;
    expect(firstPhoto).toBeTruthy();

    // Replace photo with a second image
    const secondForm = new FormData();
    secondForm.append("photo", new Blob([VALID_PNG_BYTES], { type: "image/png" }), "bon-2.png");
    const replaceRes = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "POST",
      token: annaToken,
      body: secondForm,
    });
    expect(replaceRes.status).toBe(200);
    const secondPhoto = replaceRes.data.receipt.photo;
    expect(secondPhoto).toBeTruthy();
    expect(secondPhoto).not.toBe(firstPhoto);
    expect(replaceRes.data.receipt.updated_by).toBe(anna.id);

    // Non-image file rejected (text/plain)
    const badMimeForm = new FormData();
    badMimeForm.append("photo", new Blob(["niet een afbeelding"], { type: "text/plain" }), "notes.txt");
    const badMimeRes = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "POST",
      token: bramToken,
      body: badMimeForm,
    });
    expect(badMimeRes.status).toBe(400);

    // Missing photo field rejected
    const emptyForm = new FormData();
    const emptyRes = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "POST",
      token: bramToken,
      body: emptyForm,
    });
    expect(emptyRes.status).toBe(400);

    // Non-existent receipt rejected with 404
    const missingReceiptForm = new FormData();
    missingReceiptForm.append("photo", new Blob([VALID_PNG_BYTES], { type: "image/png" }), "bon.png");
    const missingReceiptRes = await pb.api("/api/trektrack/receipts/nonexistent12345/photo", {
      method: "POST",
      token: bramToken,
      body: missingReceiptForm,
    });
    expect(missingReceiptRes.status).toBe(404);

    // Delete photo clears photo & photo_url and removes file
    const deleteRes = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "DELETE",
      token: bramToken,
    });
    expect(deleteRes.status).toBe(200);
    expect(deleteRes.data.receipt.photo).toBe("");
    expect(deleteRes.data.receipt.photo_url).toBe("");
    expect(deleteRes.data.receipt.updated_by).toBe(bram.id);

    const oldFileRes = await fetch(`${pb.baseUrl}${replaceRes.data.receipt.photo_url}`);
    expect(oldFileRes.status).toBe(404);
  });

  test("reimbursed receipt locks photo upload and deletion for non-admin members while allowing admins", async () => {
    // Admin creates a receipt already marked reimbursed
    const createRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: annaToken,
      body: {
        date: "2026-12-03",
        payer: anna.id,
        total_cents: 500,
        fruit_cents: 500,
        fruit_status: "reimbursed",
        participants: [],
      },
    });
    expect(createRes.status).toBe(201);
    const receiptId = createRes.data.receipt.id;

    // Non-admin member cannot upload photo on reimbursed receipt
    const memberForm = new FormData();
    memberForm.append("photo", new Blob([VALID_PNG_BYTES], { type: "image/png" }), "bon.png");
    const memberUpload = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "POST",
      token: bramToken,
      body: memberForm,
    });
    expect(memberUpload.status).toBe(403);

    // Admin can upload photo on reimbursed receipt
    const adminForm = new FormData();
    adminForm.append("photo", new Blob([VALID_PNG_BYTES], { type: "image/png" }), "admin-bon.png");
    const adminUpload = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "POST",
      token: annaToken,
      body: adminForm,
    });
    expect(adminUpload.status).toBe(200);
    expect(adminUpload.data.receipt.photo).toBeTruthy();

    // Non-admin member cannot delete photo on reimbursed receipt
    const memberDelete = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "DELETE",
      token: bramToken,
    });
    expect(memberDelete.status).toBe(403);

    // Admin can delete photo on reimbursed receipt
    const adminDelete = await pb.api(`/api/trektrack/receipts/${receiptId}/photo`, {
      method: "DELETE",
      token: annaToken,
    });
    expect(adminDelete.status).toBe(200);
    expect(adminDelete.data.receipt.photo).toBe("");
  });

  test("fruit-only receipt with zero participants succeeds without changing any Lunch Balance", async () => {
    const freshPb = await startTestPocketBase();
    try {
      const m1 = await freshPb.seedMember({
        email: "f1@example.com",
        password: "Password123!",
        name: "Fenna",
        role: "member",
      });
      const m2 = await freshPb.seedMember({
        email: "f2@example.com",
        password: "Password123!",
        name: "Gijs",
        role: "member",
      });
      const token = (await freshPb.authMember("f1@example.com", "Password123!")).token;

      // Record a fruit-only receipt (€8,50 total == €8,50 fruit -> €0,00 derived lunch, 0 participants)
      const createRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token,
        body: {
          date: "2026-12-03",
          payer: m1.id,
          total_cents: 850,
          fruit_cents: 850,
          note: "Appels en bananen",
          participants: [],
        },
      });
      expect(createRes.status).toBe(201);
      expect(createRes.data.receipt.total_cents).toBe(850);
      expect(createRes.data.receipt.fruit_cents).toBe(850);
      expect(createRes.data.receipt.lunch_cents).toBeUndefined();
      expect(createRes.data.receipt.fruit_status).toBe("open");
      expect(createRes.data.participants).toEqual([]);

      // Also verify omitting participants completely works for fruit-only receipts
      const omittedRes = await freshPb.api("/api/trektrack/receipts", {
        method: "POST",
        token,
        body: {
          date: "2026-12-04",
          payer: m2.id,
          total_cents: 425,
          fruit_cents: 425,
          note: "Mandarijnen",
        },
      });
      expect(omittedRes.status).toBe(201);
      expect(omittedRes.data.receipt.total_cents).toBe(425);
      expect(omittedRes.data.receipt.fruit_cents).toBe(425);
      expect(omittedRes.data.participants).toEqual([]);

      // Zero receipt_participants rows persisted
      const partsRes = await freshPb.api("/api/collections/receipt_participants/records", {
        token,
      });
      expect(partsRes.status).toBe(200);
      expect(partsRes.data.items).toEqual([]);

      // Both members remain at €0,00 Lunch Balance
      const balancesRes = await freshPb.api(
        "/api/collections/member_balances/records?filter=(archived=false)&sort=balance_cents,name",
        { token }
      );
      expect(balancesRes.status).toBe(200);
      expect(balancesRes.data.items.map((m: any) => [m.name, m.balance_cents])).toEqual([
        ["Fenna", 0],
        ["Gijs", 0],
      ]);

      // Lunch statistics also remain at zero
      const totalsRes = await freshPb.api("/api/collections/lunch_totals/records/overall", {
        token,
      });
      expect(totalsRes.status).toBe(200);
      expect(totalsRes.data).toMatchObject({
        total_lunch_runs: 0,
        total_lunch_cents: 0,
        total_participations: 0,
      });
    } finally {
      await freshPb.stop();
    }
  });

  test("rejects receipts where both total_cents and fruit_cents are 0", async () => {
    const emptyParticipantsRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: bram.id,
        total_cents: 0,
        fruit_cents: 0,
        participants: [],
      },
    });
    expect(emptyParticipantsRes.status).toBe(400);

    const withParticipantsRes = await pb.api("/api/trektrack/receipts", {
      method: "POST",
      token: bramToken,
      body: {
        date: "2026-12-03",
        payer: bram.id,
        total_cents: 0,
        fruit_cents: 0,
        participants: [anna.id, bram.id],
      },
    });
    expect(withParticipantsRes.status).toBe(400);
  });
});
