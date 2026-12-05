import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

describe("Member authentication and roles", () => {
  let pb: TestPocketBase;

  beforeAll(async () => {
    pb = await startTestPocketBase();
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("public self-registration is disabled", async () => {
    const res = await pb.api("/api/collections/users/records", {
      method: "POST",
      body: {
        email: "outsider@example.com",
        password: "Password123!",
        passwordConfirm: "Password123!",
        name: "Buitenstaander",
        role: "member",
      },
    });

    expect([400, 403]).toContain(res.status);

    const loginRes = await pb.api("/api/collections/users/auth-with-password", {
      method: "POST",
      body: {
        identity: "outsider@example.com",
        password: "Password123!",
      },
    });
    expect(loginRes.status).toBe(400);
  });

  test("admin can create member accounts and members can sign in with email and password", async () => {
    await pb.seedMember({
      email: "admin@example.com",
      password: "AdminPassword123!",
      name: "Anna Admin",
      role: "admin",
    });

    const adminAuth = await pb.authMember("admin@example.com", "AdminPassword123!");
    expect(adminAuth.record.role).toBe("admin");

    const createRes = await pb.api("/api/collections/users/records", {
      method: "POST",
      token: adminAuth.token,
      body: {
        email: "bram@example.com",
        emailVisibility: true,
        password: "MemberPassword123!",
        passwordConfirm: "MemberPassword123!",
        name: "Bram Bakker",
        role: "member",
      },
    });

    expect(createRes.status).toBe(200);
    expect(createRes.data.role).toBe("member");
    expect(createRes.data.archived).toBe(false);

    const memberAuth = await pb.authMember("bram@example.com", "MemberPassword123!");
    expect(memberAuth.record.name).toBe("Bram Bakker");
    expect(memberAuth.record.role).toBe("member");

    const forbiddenCreate = await pb.api("/api/collections/users/records", {
      method: "POST",
      token: memberAuth.token,
      body: {
        email: "clara@example.com",
        password: "MemberPassword123!",
        passwordConfirm: "MemberPassword123!",
        name: "Clara",
        role: "member",
      },
    });
    expect([400, 403]).toContain(forbiddenCreate.status);
  });

  test("member cannot self-escalate role or archived, while admin can manage member roles and archiving", async () => {
    const admin = await pb.seedMember({
      email: "admin-roles@example.com",
      password: "AdminPassword123!",
      name: "Admin Rollen",
      role: "admin",
    });
    const member = await pb.seedMember({
      email: "daan@example.com",
      password: "MemberPassword123!",
      name: "Daan de Vries",
      role: "member",
    });

    const memberAuth = await pb.authMember("daan@example.com", "MemberPassword123!");
    const adminAuth = await pb.authMember("admin-roles@example.com", "AdminPassword123!");

    // Member cannot escalate own role to admin
    const escalateRole = await pb.api(`/api/collections/users/records/${member.id}`, {
      method: "PATCH",
      token: memberAuth.token,
      body: { role: "admin" },
    });
    expect(escalateRole.status).toBe(403);

    // Member cannot archive themselves
    const selfArchive = await pb.api(`/api/collections/users/records/${member.id}`, {
      method: "PATCH",
      token: memberAuth.token,
      body: { archived: true },
    });
    expect(selfArchive.status).toBe(403);

    // Member CAN update their own display name
    const renameSelf = await pb.api(`/api/collections/users/records/${member.id}`, {
      method: "PATCH",
      token: memberAuth.token,
      body: { name: "Daan V." },
    });
    expect(renameSelf.status).toBe(200);
    expect(renameSelf.data.name).toBe("Daan V.");
    expect(renameSelf.data.role).toBe("member");
    expect(renameSelf.data.archived).toBe(false);

    // Member cannot edit another member
    const editOther = await pb.api(`/api/collections/users/records/${admin.id}`, {
      method: "PATCH",
      token: memberAuth.token,
      body: { name: "Gekraakt" },
    });
    expect([403, 404]).toContain(editOther.status);

    // Admin CAN promote and archive a member
    const adminPromote = await pb.api(`/api/collections/users/records/${member.id}`, {
      method: "PATCH",
      token: adminAuth.token,
      body: { role: "admin", archived: true },
    });
    expect(adminPromote.status).toBe(200);
    expect(adminPromote.data.role).toBe("admin");
    expect(adminPromote.data.archived).toBe(true);
  });

  test("signed-in member can refresh auth session and cannot delete members", async () => {
    const member = await pb.seedMember({
      email: "henk@example.com",
      password: "MemberPassword123!",
      name: "Henk",
      role: "member",
    });
    const other = await pb.seedMember({
      email: "iris@example.com",
      password: "MemberPassword123!",
      name: "Iris",
      role: "member",
    });

    const memberAuth = await pb.authMember("henk@example.com", "MemberPassword123!");

    const refreshRes = await pb.api("/api/collections/users/auth-refresh", {
      method: "POST",
      token: memberAuth.token,
    });
    expect(refreshRes.status).toBe(200);
    expect(refreshRes.data.record.id).toBe(member.id);
    expect(refreshRes.data.token).toBeTruthy();

    const deleteRes = await pb.api(`/api/collections/users/records/${other.id}`, {
      method: "DELETE",
      token: memberAuth.token,
    });
    expect([403, 404]).toContain(deleteRes.status);
  });
});
