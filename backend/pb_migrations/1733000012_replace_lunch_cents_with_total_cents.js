/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  // 1. Add total_cents alongside lunch_cents so existing rows can be backfilled safely.
  const receipts = app.findCollectionByNameOrId("receipts");
  receipts.fields.add(
    new NumberField({
      name: "total_cents",
      onlyInt: true,
      min: 0,
    })
  );
  app.save(receipts);

  // 2. Backfill total_cents = lunch_cents + fruit_cents for any existing receipts.
  app
    .db()
    .newQuery(
      "UPDATE receipts SET total_cents = COALESCE(lunch_cents, 0) + COALESCE(fruit_cents, 0)"
    )
    .execute();

  // 3. Update SQL read-model views BEFORE dropping lunch_cents.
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
      SELECT payer, SUM(total_cents - fruit_cents) AS total_lunch_paid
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

  const memberStats = app.findCollectionByNameOrId("member_lunch_statistics");
  memberStats.viewQuery = `
    SELECT
      u.id AS id,
      u.name,
      u.email,
      u.role,
      u.archived,
      CAST(COALESCE(paid.times_paid, 0) AS INTEGER) AS times_paid,
      CAST(COALESCE(paid.total_lunch_paid_cents, 0) AS INTEGER) AS total_lunch_paid_cents,
      CAST(COALESCE(part.lunch_participations, 0) AS INTEGER) AS lunch_participations,
      CAST(COALESCE(part.total_lunch_share_cents, 0) AS INTEGER) AS total_lunch_share_cents,
      CAST(
        CASE
          WHEN COALESCE(part.lunch_participations, 0) > 0
            THEN ROUND(CAST(part.total_lunch_share_cents AS REAL) / part.lunch_participations)
          ELSE 0
        END
      AS INTEGER) AS avg_lunch_cost_cents
    FROM users u
    LEFT JOIN (
      SELECT
        payer,
        COUNT(*) AS times_paid,
        COALESCE(SUM(total_cents - fruit_cents), 0) AS total_lunch_paid_cents
      FROM receipts
      WHERE (total_cents - fruit_cents) > 0
      GROUP BY payer
    ) paid ON paid.payer = u.id
    LEFT JOIN (
      SELECT
        rp.member,
        COUNT(*) AS lunch_participations,
        COALESCE(SUM(rp.share_cents), 0) AS total_lunch_share_cents
      FROM receipt_participants rp
      INNER JOIN receipts r ON r.id = rp.receipt
      WHERE (r.total_cents - r.fruit_cents) > 0
      GROUP BY rp.member
    ) part ON part.member = u.id
  `;
  app.save(memberStats);

  const lunchTotals = app.findCollectionByNameOrId("lunch_totals");
  lunchTotals.viewQuery = `
    SELECT
      'overall' AS id,
      CAST(COALESCE(runs.total_lunch_runs, 0) AS INTEGER) AS total_lunch_runs,
      CAST(COALESCE(runs.total_lunch_cents, 0) AS INTEGER) AS total_lunch_cents,
      CAST(COALESCE(parts.total_participations, 0) AS INTEGER) AS total_participations,
      CAST(
        CASE
          WHEN COALESCE(parts.total_participations, 0) > 0
            THEN ROUND(CAST(COALESCE(runs.total_lunch_cents, 0) AS REAL) / parts.total_participations)
          ELSE 0
        END
      AS INTEGER) AS avg_cost_per_participant_cents
    FROM (SELECT 1 AS anchor) a
    LEFT JOIN (
      SELECT
        COUNT(*) AS total_lunch_runs,
        COALESCE(SUM(total_cents - fruit_cents), 0) AS total_lunch_cents
      FROM receipts
      WHERE (total_cents - fruit_cents) > 0
    ) runs ON 1 = 1
    LEFT JOIN (
      SELECT COUNT(*) AS total_participations
      FROM receipt_participants rp
      INNER JOIN receipts r ON r.id = rp.receipt
      WHERE (r.total_cents - r.fruit_cents) > 0
    ) parts ON 1 = 1
  `;
  app.save(lunchTotals);

  // 4. Drop lunch_cents now that no view depends on it.
  const receiptsAfterViews = app.findCollectionByNameOrId("receipts");
  receiptsAfterViews.fields.removeByName("lunch_cents");
  app.save(receiptsAfterViews);
}, (app) => {
  // 1. Re-add lunch_cents.
  const receipts = app.findCollectionByNameOrId("receipts");
  receipts.fields.add(
    new NumberField({
      name: "lunch_cents",
      onlyInt: true,
      min: 0,
    })
  );
  app.save(receipts);

  // 2. Backfill lunch_cents = total_cents - fruit_cents.
  app
    .db()
    .newQuery(
      "UPDATE receipts SET lunch_cents = COALESCE(total_cents, 0) - COALESCE(fruit_cents, 0)"
    )
    .execute();

  // 3. Restore SQL views to reference lunch_cents BEFORE dropping total_cents.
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

  const memberStats = app.findCollectionByNameOrId("member_lunch_statistics");
  memberStats.viewQuery = `
    SELECT
      u.id AS id,
      u.name,
      u.email,
      u.role,
      u.archived,
      CAST(COALESCE(paid.times_paid, 0) AS INTEGER) AS times_paid,
      CAST(COALESCE(paid.total_lunch_paid_cents, 0) AS INTEGER) AS total_lunch_paid_cents,
      CAST(COALESCE(part.lunch_participations, 0) AS INTEGER) AS lunch_participations,
      CAST(COALESCE(part.total_lunch_share_cents, 0) AS INTEGER) AS total_lunch_share_cents,
      CAST(
        CASE
          WHEN COALESCE(part.lunch_participations, 0) > 0
            THEN ROUND(CAST(part.total_lunch_share_cents AS REAL) / part.lunch_participations)
          ELSE 0
        END
      AS INTEGER) AS avg_lunch_cost_cents
    FROM users u
    LEFT JOIN (
      SELECT
        payer,
        COUNT(*) AS times_paid,
        COALESCE(SUM(lunch_cents), 0) AS total_lunch_paid_cents
      FROM receipts
      WHERE lunch_cents > 0
      GROUP BY payer
    ) paid ON paid.payer = u.id
    LEFT JOIN (
      SELECT
        rp.member,
        COUNT(*) AS lunch_participations,
        COALESCE(SUM(rp.share_cents), 0) AS total_lunch_share_cents
      FROM receipt_participants rp
      INNER JOIN receipts r ON r.id = rp.receipt
      WHERE r.lunch_cents > 0
      GROUP BY rp.member
    ) part ON part.member = u.id
  `;
  app.save(memberStats);

  const lunchTotals = app.findCollectionByNameOrId("lunch_totals");
  lunchTotals.viewQuery = `
    SELECT
      'overall' AS id,
      CAST(COALESCE(runs.total_lunch_runs, 0) AS INTEGER) AS total_lunch_runs,
      CAST(COALESCE(runs.total_lunch_cents, 0) AS INTEGER) AS total_lunch_cents,
      CAST(COALESCE(parts.total_participations, 0) AS INTEGER) AS total_participations,
      CAST(
        CASE
          WHEN COALESCE(parts.total_participations, 0) > 0
            THEN ROUND(CAST(COALESCE(runs.total_lunch_cents, 0) AS REAL) / parts.total_participations)
          ELSE 0
        END
      AS INTEGER) AS avg_cost_per_participant_cents
    FROM (SELECT 1 AS anchor) a
    LEFT JOIN (
      SELECT
        COUNT(*) AS total_lunch_runs,
        COALESCE(SUM(lunch_cents), 0) AS total_lunch_cents
      FROM receipts
      WHERE lunch_cents > 0
    ) runs ON 1 = 1
    LEFT JOIN (
      SELECT COUNT(*) AS total_participations
      FROM receipt_participants rp
      INNER JOIN receipts r ON r.id = rp.receipt
      WHERE r.lunch_cents > 0
    ) parts ON 1 = 1
  `;
  app.save(lunchTotals);

  // 4. Drop total_cents.
  const receiptsAfterViews = app.findCollectionByNameOrId("receipts");
  receiptsAfterViews.fields.removeByName("total_cents");
  app.save(receiptsAfterViews);
});
