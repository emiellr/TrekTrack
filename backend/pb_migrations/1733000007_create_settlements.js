/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const users = app.findCollectionByNameOrId("users");

  const settlements = new Collection({
    type: "base",
    name: "settlements",
    listRule: '@request.auth.id != ""',
    viewRule: '@request.auth.id != ""',
    createRule: '@request.auth.role = "admin"',
    updateRule: '@request.auth.role = "admin"',
    deleteRule: '@request.auth.role = "admin"',
    fields: [
      {
        name: "member",
        type: "relation",
        collectionId: users.id,
        maxSelect: 1,
        required: true,
      },
      {
        name: "amount_cents",
        type: "number",
        onlyInt: true,
      },
      {
        name: "date",
        type: "date",
        required: true,
      },
      {
        name: "note",
        type: "text",
      },
      {
        name: "created_by",
        type: "relation",
        collectionId: users.id,
        maxSelect: 1,
      },
      {
        name: "created",
        type: "autodate",
        onCreate: true,
        onUpdate: false,
      },
      {
        name: "updated",
        type: "autodate",
        onCreate: true,
        onUpdate: true,
      },
    ],
    indexes: [
      "CREATE INDEX idx_settlements_member ON settlements (member)",
      "CREATE INDEX idx_settlements_date ON settlements (date)",
    ],
  });

  app.save(settlements);
}, (app) => {
  const settlements = app.findCollectionByNameOrId("settlements");
  app.delete(settlements);
});
