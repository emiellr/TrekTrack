/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const lunchStatistics = new Collection({
    type: "view",
    name: "lunch_statistics",
    listRule: '@request.auth.id != ""',
    viewRule: '@request.auth.id != ""',
    viewQuery: `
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
    `,
  });
  app.save(lunchStatistics);

  const lunchOverviewStatistics = new Collection({
    type: "view",
    name: "lunch_overview_statistics",
    listRule: '@request.auth.id != ""',
    viewRule: '@request.auth.id != ""',
    viewQuery: `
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
    `,
  });
  app.save(lunchOverviewStatistics);
}, (app) => {
  const lunchOverviewStatistics = app.findCollectionByNameOrId("lunch_overview_statistics");
  app.delete(lunchOverviewStatistics);

  const lunchStatistics = app.findCollectionByNameOrId("lunch_statistics");
  app.delete(lunchStatistics);
});
