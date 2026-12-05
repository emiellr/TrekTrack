import { mkdtempSync, rmSync, existsSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import net from "node:net";
import { spawn, spawnSync, type ChildProcess } from "node:child_process";

const BACKEND_ROOT = path.resolve(import.meta.dir, "../..");

function resolvePocketBaseBin(): string {
  if (process.env.POCKETBASE_BIN) {
    return process.env.POCKETBASE_BIN;
  }
  const localBin = path.join(BACKEND_ROOT, "bin", "pocketbase");
  if (existsSync(localBin)) {
    return localBin;
  }
  return "pocketbase";
}

function getFreePort(): Promise<number> {
  return new Promise((resolve, reject) => {
    const server = net.createServer();
    server.unref();
    server.on("error", reject);
    server.listen(0, "127.0.0.1", () => {
      const addr = server.address();
      if (!addr || typeof addr === "string") {
        server.close(() => reject(new Error("Could not determine free port")));
        return;
      }
      const port = addr.port;
      server.close(() => resolve(port));
    });
  });
}

export interface StartTestPocketBaseOptions {
  dataDir?: string;
  migrationsDir?: string;
  hooksDir?: string;
  keepDataDir?: boolean;
}

export interface TestPocketBase {
  baseUrl: string;
  dataDir: string;
  superuserEmail: string;
  superuserPassword: string;
  superuserToken: () => Promise<string>;
  api: (
    path: string,
    options?: {
      method?: string;
      token?: string;
      body?: unknown;
    }
  ) => Promise<{ status: number; data: any }>;
  seedMember: (input: {
    email: string;
    password: string;
    name: string;
    role: "member" | "admin";
    archived?: boolean;
  }) => Promise<any>;
  authMember: (email: string, password: string) => Promise<{ token: string; record: any }>;
  stop: () => Promise<void>;
}

export async function startTestPocketBase(
  options: StartTestPocketBaseOptions = {}
): Promise<TestPocketBase> {
  const bin = resolvePocketBaseBin();
  const dataDir = options.dataDir ?? mkdtempSync(path.join(tmpdir(), "trektrack-pb-"));
  const migrationsDir = options.migrationsDir ?? path.join(BACKEND_ROOT, "pb_migrations");
  const hooksDir = options.hooksDir ?? path.join(BACKEND_ROOT, "pb_hooks");
  const keepDataDir = options.keepDataDir ?? false;
  const port = await getFreePort();
  const baseUrl = `http://127.0.0.1:${port}`;

  const superuserEmail = "superuser@trektrack.test";
  const superuserPassword = "SuperuserPass123!";

  // Run migrations and create superuser before serving.
  const upsertArgs = [
    "superuser",
    "upsert",
    superuserEmail,
    superuserPassword,
    `--dir=${dataDir}`,
    `--migrationsDir=${migrationsDir}`,
    `--hooksDir=${hooksDir}`,
  ];
  const upsert = spawnSync(bin, upsertArgs, { encoding: "utf-8" });
  if (upsert.status !== 0) {
    if (!keepDataDir) {
      rmSync(dataDir, { recursive: true, force: true });
    }
    throw new Error(
      `pocketbase superuser upsert failed (exit ${upsert.status}):\n${upsert.stdout}\n${upsert.stderr}`
    );
  }

  let output = "";
  const child: ChildProcess = spawn(
    bin,
    [
      "serve",
      `--http=127.0.0.1:${port}`,
      `--dir=${dataDir}`,
      `--migrationsDir=${migrationsDir}`,
      `--hooksDir=${hooksDir}`,
    ],
    { stdio: ["ignore", "pipe", "pipe"] }
  );
  child.stdout?.on("data", (chunk) => {
    output += chunk.toString();
  });
  child.stderr?.on("data", (chunk) => {
    output += chunk.toString();
  });

  // Wait for /api/health
  const deadline = Date.now() + 10_000;
  let healthy = false;
  while (Date.now() < deadline) {
    if (child.exitCode !== null) {
      if (!keepDataDir) {
        rmSync(dataDir, { recursive: true, force: true });
      }
      throw new Error(`pocketbase exited early (${child.exitCode}):\n${output}`);
    }
    try {
      const res = await fetch(`${baseUrl}/api/health`);
      if (res.ok) {
        healthy = true;
        break;
      }
    } catch {
      // retry
    }
    await new Promise((r) => setTimeout(r, 50));
  }

  if (!healthy) {
    child.kill("SIGKILL");
    if (!keepDataDir) {
      rmSync(dataDir, { recursive: true, force: true });
    }
    throw new Error(`pocketbase did not become healthy in time:\n${output}`);
  }

  let cachedSuperuserToken: string | null = null;

  const api: TestPocketBase["api"] = async (reqPath, options = {}) => {
    const headers: Record<string, string> = {};
    if (options.token) {
      headers["Authorization"] = options.token;
    }
    let body: BodyInit | undefined;
    if (options.body instanceof FormData) {
      body = options.body;
    } else if (options.body !== undefined) {
      headers["Content-Type"] = "application/json";
      body = JSON.stringify(options.body);
    }
    const res = await fetch(`${baseUrl}${reqPath}`, {
      method: options.method ?? "GET",
      headers,
      body,
    });
    const text = await res.text();
    let data: any = null;
    if (text) {
      try {
        data = JSON.parse(text);
      } catch {
        data = text;
      }
    }
    return { status: res.status, data };
  };

  const superuserToken = async (): Promise<string> => {
    if (cachedSuperuserToken) return cachedSuperuserToken;
    const res = await api("/api/collections/_superusers/auth-with-password", {
      method: "POST",
      body: { identity: superuserEmail, password: superuserPassword },
    });
    if (res.status !== 200 || !res.data?.token) {
      throw new Error(`Failed to authenticate superuser: ${res.status} ${JSON.stringify(res.data)}`);
    }
    cachedSuperuserToken = res.data.token;
    return cachedSuperuserToken!;
  };

  const seedMember: TestPocketBase["seedMember"] = async (input) => {
    const token = await superuserToken();
    const res = await api("/api/collections/users/records", {
      method: "POST",
      token,
      body: {
        email: input.email,
        emailVisibility: true,
        password: input.password,
        passwordConfirm: input.password,
        name: input.name,
        role: input.role,
        archived: input.archived ?? false,
        verified: true,
      },
    });
    if (res.status !== 200) {
      throw new Error(`Failed to seed member ${input.email}: ${res.status} ${JSON.stringify(res.data)}`);
    }
    return res.data;
  };

  const authMember: TestPocketBase["authMember"] = async (email, password) => {
    const res = await api("/api/collections/users/auth-with-password", {
      method: "POST",
      body: { identity: email, password },
    });
    if (res.status !== 200 || !res.data?.token) {
      throw new Error(`Failed to authenticate ${email}: ${res.status} ${JSON.stringify(res.data)}`);
    }
    return { token: res.data.token, record: res.data.record };
  };

  const stop = async () => {
    if (child.exitCode === null) {
      child.kill("SIGTERM");
      await new Promise<void>((resolve) => {
        const timer = setTimeout(() => {
          if (child.exitCode === null) child.kill("SIGKILL");
          resolve();
        }, 2000);
        child.once("exit", () => {
          clearTimeout(timer);
          resolve();
        });
      });
    }
    if (!keepDataDir) {
      rmSync(dataDir, { recursive: true, force: true });
    }
  };

  return {
    baseUrl,
    dataDir,
    superuserEmail,
    superuserPassword,
    superuserToken,
    api,
    seedMember,
    authMember,
    stop,
  };
}
