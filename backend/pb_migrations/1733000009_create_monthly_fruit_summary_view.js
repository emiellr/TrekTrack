/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const monthlyFruitSummary = new Collection({
    type: "view",
    name: "monthly_fruit_summary",
    listRule: '@request.auth.id != ""',
    viewRule: '@request.auth.id != ""',
    viewQuery: `
      SELECT
        (substr(r.date, 1, 7) || '_' || r.payer) AS id,
        substr(r.date, 1, 7) AS month,
        r.payer AS member,
        u.name AS member_name,
        u.email AS member_email,
        u.archived AS member_archived,
        CAST(
          COALESCE(SUM(CASE WHEN r.fruit_status = 'open' THEN r.fruit_cents ELSE 0 END), 0)
        AS INTEGER) AS open_cents,
        CAST(
          COALESCE(SUM(CASE WHEN r.fruit_status = 'reimbursed' THEN r.fruit_cents ELSE 0 END), 0)
        AS INTEGER) AS reimbursed_cents,
        CAST(
          COALESCE(SUM(r.fruit_cents), 0)
        AS INTEGER) AS total_cents,
        CAST(
          COALESCE(SUM(CASE WHEN r.fruit_status = 'open' THEN 1 ELSE 0 END), 0)
        AS INTEGER) AS open_count,
        CAST(
          COALESCE(SUM(CASE WHEN r.fruit_status = 'reimbursed' THEN 1 ELSE 0 END), 0)
        AS INTEGER) AS reimbursed_count,
        CAST(COUNT(r.id) AS INTEGER) AS receipt_count
      FROM receipts r
      INNER JOIN users u ON u.id = r.payer
      WHERE r.fruit_cents > 0
      GROUP BY substr(r.date, 1, 7), r.payer
    `,
  });

  app.save(monthlyFruitSummary);
}, (app) => {
  const monthlyFruitSummary = app.findCollectionByNameOrId("monthly_fruit_summary");
  app.delete(monthlyFruitSummary);
});
