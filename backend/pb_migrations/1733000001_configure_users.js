/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  const users = app.findCollectionByNameOrId("users");

  users.listRule = '@request.auth.id != ""';
  users.viewRule = '@request.auth.id != ""';
  users.createRule = '@request.auth.role = "admin"';
  users.updateRule = '@request.auth.role = "admin" || @request.auth.id = id';
  users.deleteRule = '@request.auth.role = "admin"';

  users.fields.add(
    new SelectField({
      name: "role",
      values: ["member", "admin"],
      maxSelect: 1,
      required: true,
    })
  );

  users.fields.add(
    new BoolField({
      name: "archived",
    })
  );

  app.save(users);
}, (app) => {
  const users = app.findCollectionByNameOrId("users");

  users.listRule = "id = @request.auth.id";
  users.viewRule = "id = @request.auth.id";
  users.createRule = "";
  users.updateRule = "id = @request.auth.id";
  users.deleteRule = "id = @request.auth.id";

  users.fields.removeByName("role");
  users.fields.removeByName("archived");

  app.save(users);
});
