/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const users = app.findCollectionByNameOrId("users");
  const receipts = app.findCollectionByNameOrId("receipts");

  const receiptItems = new Collection({
    type: "base",
    name: "receipt_items",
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
      { name: "name", type: "text", required: true },
      { name: "amount_cents", type: "number", onlyInt: true, min: 0 },
      { name: "quantity", type: "number", onlyInt: true, min: 1, required: true },
      {
        name: "category",
        type: "select",
        values: ["lunch", "fruit", "other"],
        maxSelect: 1,
        required: true,
      },
      {
        name: "assigned_to",
        type: "relation",
        collectionId: users.id,
        maxSelect: 1,
        required: false,
      },
      { name: "created", type: "autodate", onCreate: true, onUpdate: false },
      { name: "updated", type: "autodate", onCreate: true, onUpdate: true },
    ],
    indexes: [
      "CREATE INDEX idx_receipt_items_receipt ON receipt_items (receipt)",
      "CREATE INDEX idx_receipt_items_assigned_to ON receipt_items (assigned_to)",
    ],
  });
  app.save(receiptItems);
}, (app) => {
  const receiptItems = app.findCollectionByNameOrId("receipt_items");
  app.delete(receiptItems);
});
