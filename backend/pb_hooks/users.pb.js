/// <reference path="../pb_data/types.d.ts" />

onRecordUpdateRequest((e) => {
  if (!e.hasSuperuserAuth() && e.auth?.getString("role") !== "admin") {
    const original = e.record.original();
    const roleChanged = e.record.getString("role") !== original.getString("role");
    const archivedChanged = e.record.getBool("archived") !== original.getBool("archived");

    if (roleChanged || archivedChanged) {
      throw new ForbiddenError("Alleen beheerders kunnen rollen of archivering wijzigen.");
    }
  }

  e.next();
}, "users");
