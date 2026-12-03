/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const memberBalances = new Collection({
    type: "view",
    name: "member_balances",
    listRule: '@request.auth.id != ""',
    viewRule: '@request.auth.id != ""',
    viewQuery: `
      SELECT
        u.id AS id,
        u.name,
        u.email,
        u.role,
        u.archived,
        0 AS balance_cents
      FROM users u
    `,
  });

  app.save(memberBalances);
}, (app) => {
  const memberBalances = app.findCollectionByNameOrId("member_balances");
  app.delete(memberBalances);
});
