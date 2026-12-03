/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const users = app.findCollectionByNameOrId("users");

  const receipts = new Collection({
    type: "base",
    name: "receipts",
    listRule: '@request.auth.id != ""',
    viewRule: '@request.auth.id != ""',
    createRule: null,
    updateRule: null,
    deleteRule: null,
    fields: [
      { name: "date", type: "date", required: true },
      { name: "payer", type: "relation", collectionId: users.id, maxSelect: 1, required: true },
      { name: "lunch_cents", type: "number", onlyInt: true, min: 0 },
      { name: "fruit_cents", type: "number", onlyInt: true, min: 0 },
      {
        name: "fruit_status",
        type: "select",
        values: ["open", "reimbursed"],
        maxSelect: 1,
        required: true,
      },
      { name: "note", type: "text" },
      {
        name: "source",
        type: "select",
        values: ["manual", "ocr", "ah_api"],
        maxSelect: 1,
        required: true,
      },
      { name: "external_id", type: "text" },
      { name: "created_by", type: "relation", collectionId: users.id, maxSelect: 1 },
      { name: "updated_by", type: "relation", collectionId: users.id, maxSelect: 1 },
      { name: "created", type: "autodate", onCreate: true, onUpdate: false },
      { name: "updated", type: "autodate", onCreate: true, onUpdate: true },
    ],
    indexes: [
      "CREATE UNIQUE INDEX idx_receipts_external_id ON receipts (external_id) WHERE external_id != ''",
      "CREATE INDEX idx_receipts_payer ON receipts (payer)",
      "CREATE INDEX idx_receipts_date ON receipts (date)",
    ],
  });
  app.save(receipts);

  const receiptParticipants = new Collection({
    type: "base",
    name: "receipt_participants",
    listRule: '@request.auth.id != ""',
    viewRule: '@request.auth.id != ""',
    createRule: null,
    updateRule: null,
    deleteRule: null,
    fields: [
      {
        name: "receipt",
        type: "relation",
        collectionId: receipts.id,
        maxSelect: 1,
        required: true,
        cascadeDelete: true,
      },
      { name: "member", type: "relation", collectionId: users.id, maxSelect: 1, required: true },
      { name: "personal_extra_cents", type: "number", onlyInt: true, min: 0 },
      { name: "share_cents", type: "number", onlyInt: true, min: 0 },
    ],
    indexes: [
      "CREATE UNIQUE INDEX idx_receipt_participants_unique ON receipt_participants (receipt, member)",
      "CREATE INDEX idx_receipt_participants_member ON receipt_participants (member)",
    ],
  });
  app.save(receiptParticipants);
}, (app) => {
  const receiptParticipants = app.findCollectionByNameOrId("receipt_participants");
  app.delete(receiptParticipants);

  const receipts = app.findCollectionByNameOrId("receipts");
  app.delete(receipts);
});
