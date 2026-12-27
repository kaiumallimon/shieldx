// ShieldX sync Worker. Stores only encrypted vault blobs; the server
// never sees master passwords, vault keys, or plaintext entries.

const TOKEN_TTL_SECONDS = 60 * 60; // access token: 1 hour
const SESSION_TTL_SECONDS = 30 * 24 * 60 * 60; // refresh session: 30 days
const MAX_VAULT_BYTES = 2 * 1024 * 1024;
const MAX_VERSIONS_KEPT = 20;
const PBKDF2_ITERATIONS = 100_000;

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

function error(message, status) {
  return json({ error: message }, status);
}

const encoder = new TextEncoder();

function toHex(buffer) {
  return [...new Uint8Array(buffer)]
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function fromHex(hex) {
  const bytes = new Uint8Array(hex.length / 2);
  for (let i = 0; i < bytes.length; i++) {
    bytes[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  }
  return bytes;
}

async function sha256Hex(text) {
  return toHex(await crypto.subtle.digest("SHA-256", encoder.encode(text)));
}

async function hashAuthKey(authKeyHex, saltHex) {
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(authKeyHex),
    "PBKDF2",
    false,
    ["deriveBits"],
  );
  const bits = await crypto.subtle.deriveBits(
    {
      name: "PBKDF2",
      hash: "SHA-256",
      salt: fromHex(saltHex),
      iterations: PBKDF2_ITERATIONS,
    },
    key,
    256,
  );
  return toHex(bits);
}

function timingSafeEqual(a, b) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

function base64Url(bytes) {
  return btoa(String.fromCharCode(...new Uint8Array(bytes)))
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replaceAll("=", "");
}

async function signToken(env, userId) {
  const header = base64Url(encoder.encode(JSON.stringify({ alg: "HS256", typ: "JWT" })));
  const now = Math.floor(Date.now() / 1000);
  const payload = base64Url(
    encoder.encode(
      JSON.stringify({ sub: userId, iat: now, exp: now + TOKEN_TTL_SECONDS }),
    ),
  );
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(env.JWT_SECRET),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "HMAC",
    key,
    encoder.encode(`${header}.${payload}`),
  );
  return `${header}.${payload}.${base64Url(signature)}`;
}

async function verifyToken(env, token) {
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(env.JWT_SECRET),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["verify"],
  );
  const signature = Uint8Array.from(
    atob(parts[2].replaceAll("-", "+").replaceAll("_", "/")),
    (c) => c.charCodeAt(0),
  );
  const valid = await crypto.subtle.verify(
    "HMAC",
    key,
    signature,
    encoder.encode(`${parts[0]}.${parts[1]}`),
  );
  if (!valid) return null;
  const payload = JSON.parse(
    atob(parts[1].replaceAll("-", "+").replaceAll("_", "/")),
  );
  if (payload.exp < Math.floor(Date.now() / 1000)) return null;
  return payload.sub;
}

async function createSession(env, userId) {
  const refreshToken = toHex(crypto.getRandomValues(new Uint8Array(32)));
  const now = Math.floor(Date.now() / 1000);
  await env.DB.prepare(
    "INSERT INTO sessions (token_hash, user_id, expires_at) VALUES (?, ?, ?)",
  )
    .bind(await sha256Hex(refreshToken), userId, now + SESSION_TTL_SECONDS)
    .run();
  return {
    accessToken: await signToken(env, userId),
    refreshToken,
    expiresIn: TOKEN_TTL_SECONDS,
  };
}

function validEmail(email) {
  return typeof email === "string" && /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email);
}

function validAuthKey(authKey) {
  return typeof authKey === "string" && /^[0-9a-f]{64}$/.test(authKey);
}

async function register(request, env) {
  const { email, authKey } = await request.json().catch(() => ({}));
  if (!validEmail(email) || !validAuthKey(authKey)) {
    return error("Invalid email or auth key.", 400);
  }
  const normalized = email.trim().toLowerCase();
  const existing = await env.DB.prepare("SELECT id FROM users WHERE email = ?")
    .bind(normalized)
    .first();
  if (existing) return error("Account already exists. Sign in instead.", 409);

  const salt = toHex(crypto.getRandomValues(new Uint8Array(16)));
  const userId = crypto.randomUUID();
  await env.DB.prepare(
    "INSERT INTO users (id, email, auth_salt, auth_hash, created_at) VALUES (?, ?, ?, ?, ?)",
  )
    .bind(
      userId,
      normalized,
      salt,
      await hashAuthKey(authKey, salt),
      Math.floor(Date.now() / 1000),
    )
    .run();
  return json(await createSession(env, userId), 201);
}

async function login(request, env) {
  const { email, authKey } = await request.json().catch(() => ({}));
  if (!validEmail(email) || !validAuthKey(authKey)) {
    return error("Invalid email or auth key.", 400);
  }
  const user = await env.DB.prepare(
    "SELECT id, auth_salt, auth_hash FROM users WHERE email = ?",
  )
    .bind(email.trim().toLowerCase())
    .first();
  // Hash either way so timing does not reveal whether the account exists.
  const candidate = await hashAuthKey(
    authKey,
    user?.auth_salt ?? "00".repeat(16),
  );
  if (!user || !timingSafeEqual(candidate, user.auth_hash)) {
    return error("Wrong email or master password.", 401);
  }
  return json(await createSession(env, user.id));
}

async function refresh(request, env) {
  const { refreshToken } = await request.json().catch(() => ({}));
  if (typeof refreshToken !== "string") return error("Missing refresh token.", 400);
  const tokenHash = await sha256Hex(refreshToken);
  const session = await env.DB.prepare(
    "SELECT user_id, expires_at FROM sessions WHERE token_hash = ?",
  )
    .bind(tokenHash)
    .first();
  if (!session || session.expires_at < Math.floor(Date.now() / 1000)) {
    return error("Session expired. Sign in again.", 401);
  }
  // Rotate: the old refresh token is single-use.
  await env.DB.prepare("DELETE FROM sessions WHERE token_hash = ?")
    .bind(tokenHash)
    .run();
  return json(await createSession(env, session.user_id));
}

async function requireUser(request, env) {
  const header = request.headers.get("authorization") ?? "";
  if (!header.startsWith("Bearer ")) return null;
  return verifyToken(env, header.slice(7));
}


async function changeAuth(request, env) {
  const userId = await requireUser(request, env);
  if (!userId) return error("Unauthorized.", 401);
  const { currentAuthKey, newAuthKey } = await request.json().catch(() => ({}));
  if (!validAuthKey(currentAuthKey) || !validAuthKey(newAuthKey)) {
    return error("Invalid auth key.", 400);
  }
  const user = await env.DB.prepare(
    "SELECT auth_salt, auth_hash FROM users WHERE id = ?",
  )
    .bind(userId)
    .first();
  if (!user) return error("Unauthorized.", 401);
  const candidate = await hashAuthKey(currentAuthKey, user.auth_salt);
  if (!timingSafeEqual(candidate, user.auth_hash)) {
    return error("Current master password is incorrect.", 403);
  }
  const salt = toHex(crypto.getRandomValues(new Uint8Array(16)));
  await env.DB.batch([
    env.DB.prepare(
      "UPDATE users SET auth_salt = ?, auth_hash = ? WHERE id = ?",
    ).bind(salt, await hashAuthKey(newAuthKey, salt), userId),
    // Revoke every existing session; a fresh one is issued below.
    env.DB.prepare("DELETE FROM sessions WHERE user_id = ?").bind(userId),
  ]);
  return json(await createSession(env, userId));
}


async function deleteAccount(request, env) {
  const userId = await requireUser(request, env);
  if (!userId) return error("Unauthorized.", 401);
  const { authKey } = await request.json().catch(() => ({}));
  if (!validAuthKey(authKey)) return error("Invalid auth key.", 400);
  const user = await env.DB.prepare(
    "SELECT auth_salt, auth_hash FROM users WHERE id = ?",
  )
    .bind(userId)
    .first();
  if (!user) return error("Unauthorized.", 401);
  const candidate = await hashAuthKey(authKey, user.auth_salt);
  if (!timingSafeEqual(candidate, user.auth_hash)) {
    return error("Master password is incorrect.", 403);
  }
  await env.DB.batch([
    env.DB.prepare("DELETE FROM vaults WHERE user_id = ?").bind(userId),
    env.DB.prepare("DELETE FROM sessions WHERE user_id = ?").bind(userId),
    env.DB.prepare("DELETE FROM users WHERE id = ?").bind(userId),
  ]);
  return json({ ok: true });
}

async function listVaultVersions(request, env) {
  const userId = await requireUser(request, env);
  if (!userId) return error("Unauthorized.", 401);
  const rows = await env.DB.prepare(
    "SELECT version, updated_at FROM vaults WHERE user_id = ? ORDER BY version DESC",
  )
    .bind(userId)
    .all();
  return json({
    versions: rows.results.map((row) => ({
      version: row.version,
      updatedAt: row.updated_at,
    })),
  });
}

async function getVault(request, env) {
  const userId = await requireUser(request, env);
  if (!userId) return error("Unauthorized.", 401);
  const wanted = Number(new URL(request.url).searchParams.get("version"));
  const row = Number.isInteger(wanted) && wanted > 0
    ? await env.DB.prepare(
        "SELECT version, blob, updated_at FROM vaults WHERE user_id = ? AND version = ?",
      )
        .bind(userId, wanted)
        .first()
    : await env.DB.prepare(
        "SELECT version, blob, updated_at FROM vaults WHERE user_id = ? ORDER BY version DESC LIMIT 1",
      )
        .bind(userId)
        .first();
  if (!row) return json({ version: 0, blob: null, updatedAt: null });
  return json({ version: row.version, blob: row.blob, updatedAt: row.updated_at });
}

async function putVault(request, env) {
  const userId = await requireUser(request, env);
  if (!userId) return error("Unauthorized.", 401);
  const { baseVersion, blob } = await request.json().catch(() => ({}));
  if (!Number.isInteger(baseVersion) || typeof blob !== "string") {
    return error("baseVersion and blob are required.", 400);
  }
  if (encoder.encode(blob).length > MAX_VAULT_BYTES) {
    return error("Vault is too large.", 413);
  }
  const current = await env.DB.prepare(
    "SELECT MAX(version) AS version FROM vaults WHERE user_id = ?",
  )
    .bind(userId)
    .first();
  const currentVersion = current?.version ?? 0;
  if (baseVersion !== currentVersion) {
    return json(
      { error: "Vault changed on another device. Pull first.", version: currentVersion },
      409,
    );
  }
  const version = currentVersion + 1;
  const now = Math.floor(Date.now() / 1000);
  await env.DB.batch([
    env.DB.prepare(
      "INSERT INTO vaults (user_id, version, blob, updated_at) VALUES (?, ?, ?, ?)",
    ).bind(userId, version, blob, now),
    env.DB.prepare(
      `DELETE FROM vaults WHERE user_id = ? AND version <= ?`,
    ).bind(userId, version - MAX_VERSIONS_KEPT),
  ]);
  return json({ version, updatedAt: now });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const route = `${request.method} ${url.pathname}`;
    try {
      switch (route) {
        case "POST /v1/register":
          return register(request, env);
        case "POST /v1/login":
          return login(request, env);
        case "POST /v1/refresh":
          return refresh(request, env);
        case "POST /v1/change-auth":
          return changeAuth(request, env);
        case "DELETE /v1/account":
          return deleteAccount(request, env);
        case "GET /v1/vault/versions":
          return listVaultVersions(request, env);
        case "GET /v1/vault":
          return getVault(request, env);
        case "PUT /v1/vault":
          return putVault(request, env);
        case "GET /health":
          return json({ ok: true });
        default:
          return error("Not found.", 404);
      }
    } catch {
      return error("Server error.", 500);
    }
  },
};
