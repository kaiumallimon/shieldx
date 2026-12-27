# ShieldX sync server

Cloudflare Worker + D1. Stores only encrypted vault blobs (versioned,
last 20 kept). The server never sees master passwords or plaintext.

Auth: the app derives an auth key from the master password (separate
salt from the vault key) and sends its hex; the server stores a
PBKDF2 hash of it. Login returns a 1-hour JWT plus a rotating
30-day refresh token (only its SHA-256 is stored).

Endpoints:
- POST /v1/register {email, authKey}
- POST /v1/login {email, authKey}
- POST /v1/refresh {refreshToken}
- GET /v1/vault (Bearer) -> {version, blob, updatedAt}
- PUT /v1/vault (Bearer) {baseVersion, blob} -> 409 if stale

Deploy:
1. npx wrangler d1 create shieldx-sync
2. Put the database_id into wrangler.toml
3. npx wrangler d1 migrations apply shieldx-sync --remote
4. npx wrangler secret put JWT_SECRET
5. npx wrangler deploy
