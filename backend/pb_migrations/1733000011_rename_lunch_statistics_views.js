/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const memberStats = app.findCollectionByNameOrId("lunch_statistics");
  memberStats.name = "member_lunch_statistics";
  app.save(memberStats);

  const lunchTotals = app.findCollectionByNameOrId("lunch_overview_statistics");
  lunchTotals.name = "lunch_totals";
  app.save(lunchTotals);
}, (app) => {
  const lunchTotals = app.findCollectionByNameOrId("lunch_totals");
  lunchTotals.name = "lunch_overview_statistics";
  app.save(lunchTotals);

  const memberStats = app.findCollectionByNameOrId("member_lunch_statistics");
  memberStats.name = "lunch_statistics";
  app.save(memberStats);
});
