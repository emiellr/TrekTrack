import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { startTestPocketBase, type TestPocketBase } from "./helpers/pocketbase";

describe("member_balances view", () => {
  let pb: TestPocketBase;

  beforeAll(async () => {
    pb = await startTestPocketBase();
  });

  afterAll(async () => {
    await pb?.stop();
  });

  test("unauthenticated visitors cannot read member balances", async () => {
    await pb.seedMember({
      email: "emma@example.com",
      password: "Password123!",
      name: "Emma",
      role: "member",
    });

    const res = await pb.api("/api/collections/member_balances/records");
    expect(res.status).toBe(200);
    expect(res.data.items).toEqual([]);
  });

  test("authenticated member can list active members with 0 balance_cents", async () => {
    await pb.seedMember({
      email: "finn@example.com",
      password: "Password123!",
      name: "Finn",
      role: "member",
    });
    await pb.seedMember({
      email: "gerda@example.com",
      password: "Password123!",
      name: "Gerda",
      role: "admin",
    });
    await pb.seedMember({
      email: "oud@example.com",
      password: "Password123!",
      name: "Oud Collega",
      role: "member",
      archived: true,
    });

    const auth = await pb.authMember("finn@example.com", "Password123!");
    const res = await pb.api(
      "/api/collections/member_balances/records?filter=(archived=false)&sort=balance_cents,name",
      { token: auth.token }
    );

    expect(res.status).toBe(200);
    const names = res.data.items.map((item: any) => item.name);
    expect(names).toContain("Finn");
    expect(names).toContain("Gerda");
    expect(names).not.toContain("Oud Collega");

    const finn = res.data.items.find((item: any) => item.name === "Finn");
    expect(finn.balance_cents).toBe(0);
    expect(finn.role).toBe("member");
    expect(finn.archived).toBe(false);
    expect(finn.email).toBe("finn@example.com");
  });
});
