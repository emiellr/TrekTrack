/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const memberBalances = app.findCollectionByNameOrId("member_balances");

  memberBalances.viewQuery = `
    SELECT
      u.id AS id,
      u.name,
      u.email,
      u.role,
      u.archived,
      CAST(
        COALESCE(paid.total_lunch_paid, 0)
        - COALESCE(shares.total_lunch_shares, 0)
        + COALESCE(sett.total_settlements, 0)
      AS INTEGER) AS balance_cents
    FROM users u
    LEFT JOIN (
      SELECT payer, SUM(lunch_cents) AS total_lunch_paid
      FROM receipts
      GROUP BY payer
    ) paid ON paid.payer = u.id
    LEFT JOIN (
      SELECT member, SUM(share_cents) AS total_lunch_shares
      FROM receipt_participants
      GROUP BY member
    ) shares ON shares.member = u.id
    LEFT JOIN (
      SELECT member, SUM(amount_cents) AS total_settlements
      FROM settlements
      GROUP BY member
    ) sett ON sett.member = u.id
  `;

  app.save(memberBalances);
}, (app) => {
  const memberBalances = app.findCollectionByNameOrId("member_balances");

  memberBalances.viewQuery = `
    SELECT
      u.id AS id,
      u.name,
      u.email,
      u.role,
      u.archived,
      CAST(
        COALESCE(paid.total_lunch_paid, 0) - COALESCE(shares.total_lunch_shares, 0)
      AS INTEGER) AS balance_cents
    FROM users u
    LEFT JOIN (
      SELECT payer, SUM(lunch_cents) AS total_lunch_paid
      FROM receipts
      GROUP BY payer
    ) paid ON paid.payer = u.id
    LEFT JOIN (
      SELECT member, SUM(share_cents) AS total_lunch_shares
      FROM receipt_participants
      GROUP BY member
    ) shares ON shares.member = u.id
  `;

  app.save(memberBalances);
});
