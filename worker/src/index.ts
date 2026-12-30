import {
  decryptIdentifier,
  encryptIdentifier,
  generateOtpCode,
  maskIdentifier,
  sha256Hex,
  timingSafeEqual,
} from "./crypto";
import {
  checkBreaches,
  Env,
  IdentifierKind,
  sendOtp,
  sendPushAlert,
} from "./providers";
import {
  cleanupExpiredFamilyRecords,
  handleFamilyInvite,
  handleFamilyJoin,
  handleFamilyLeave,
  handleFamilyRemoveMember,
  handleFamilyRevokeInvite,
  handleFamilyStatus,
} from "./family";
import { handleExpandUrl } from "./expand";

interface MonitoredRow {
  id: string;
  device_id: string;
  kind: IdentifierKind;
  value_encrypted: string;
  masked_label: string;
  verified: number;
  last_checked_at: string | null;
  last_breaches_json: string;
  created_at: string;
}

interface OtpRow {
  id: string;
  monitor_id: string;
  code_hash: string;
  attempts: number;
  expires_at: string;
}

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "https://linksniff.app",
  "Access-Control-Allow-Methods": "GET,POST,DELETE,OPTIONS",
  "Access-Control-Allow-Headers":
    "Content-Type,X-LinkSniff-Pro-Receipt,X-LinkSniff-Owner-Token,X-LinkSniff-Member-Token",
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      ...CORS_HEADERS,
    },
  });
}

function normalizeIdentifier(
  kind: IdentifierKind,
  raw: string,
): string | null {
  const trimmed = raw.trim();
  if (kind === "email") {
    const email = trimmed.toLowerCase();
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return null;
    return email;
  }
  // Accept Australian local (04...) or international E.164 (+61...).
  const compact = trimmed.replace(/[\s\-()]/g, "");
  if (/^04\d{8}$/.test(compact)) {
    return `+61${compact.slice(1)}`;
  }
  if (/^\+[1-9]\d{7,14}$/.test(compact)) {
    return compact;
  }
  return null;
}

function parseBreachesJson(raw: string): string[] {
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed)
      ? parsed.filter((item): item is string => typeof item === "string")
      : [];
  } catch {
    return [];
  }
}

function verifyProAccess(request: Request, env: Env): boolean {
  // Set REQUIRE_PRO_HEADER="true" only after wiring App Store Server API /
  // Google Play Developer API receipt validation here.
  if (env.REQUIRE_PRO_HEADER !== "true") {
    return true;
  }
  const receipt = request.headers.get("X-LinkSniff-Pro-Receipt");
  return Boolean(receipt && receipt.trim().length > 20);
}

async function handleStartOtp(request: Request, env: Env): Promise<Response> {
  if (!verifyProAccess(request, env)) {
    return jsonResponse({ error: "Active Sniffy Pro subscription required." }, 403);
  }
  if (!env.MONITOR_ENCRYPTION_KEY) {
    return jsonResponse(
      { error: "MONITOR_ENCRYPTION_KEY is not configured on the Worker." },
      500,
    );
  }

  const body = (await request.json().catch(() => null)) as {
    deviceId?: string;
    kind?: string;
    value?: string;
  } | null;

  const deviceId = body?.deviceId?.trim() ?? "";
  const kind = body?.kind === "phone" ? "phone" : body?.kind === "email" ? "email" : null;
  if (deviceId.length < 8 || !kind || typeof body?.value !== "string") {
    return jsonResponse({ error: "Invalid deviceId, kind, or value." }, 400);
  }

  const normalized = normalizeIdentifier(kind, body.value);
  if (!normalized) {
    return jsonResponse(
      {
        error:
          kind === "email"
            ? "Please enter a valid email address."
            : "Please enter a valid Australian (04…) or international (+…) phone number.",
      },
      400,
    );
  }

  const valueHash = await sha256Hex(`${kind}:${normalized}`);
  const maskedLabel = maskIdentifier(kind, normalized);
  const now = new Date().toISOString();

  const existing = await env.MONITOR_DB.prepare(
    "SELECT id, verified FROM monitored_items WHERE device_id = ? AND value_hash = ?",
  )
    .bind(deviceId, valueHash)
    .first<{ id: string; verified: number }>();

  let monitorId: string;
  if (existing) {
    if (existing.verified === 1) {
      return jsonResponse({ error: "Already monitoring this entry." }, 409);
    }
    monitorId = existing.id;
  } else {
    monitorId = crypto.randomUUID();
    const encrypted = await encryptIdentifier(
      normalized,
      env.MONITOR_ENCRYPTION_KEY,
    );
    await env.MONITOR_DB.prepare(
      `INSERT INTO monitored_items
        (id, device_id, kind, value_encrypted, value_hash, masked_label, verified, created_at)
       VALUES (?, ?, ?, ?, ?, ?, 0, ?)`,
    )
      .bind(monitorId, deviceId, kind, encrypted, valueHash, maskedLabel, now)
      .run();
  }

  // Clear older OTP challenges for this item.
  await env.MONITOR_DB.prepare(
    "DELETE FROM otp_challenges WHERE monitor_id = ?",
  )
    .bind(monitorId)
    .run();

  const code = generateOtpCode();
  const codeHash = await sha256Hex(`${monitorId}:${code}`);
  const expiresAt = new Date(Date.now() + 10 * 60 * 1000).toISOString();

  await env.MONITOR_DB.prepare(
    `INSERT INTO otp_challenges (id, monitor_id, code_hash, attempts, expires_at, created_at)
     VALUES (?, ?, ?, 0, ?, ?)`,
  )
    .bind(crypto.randomUUID(), monitorId, codeHash, expiresAt, now)
    .run();

  const dispatch = await sendOtp(env, kind, normalized, code);

  return jsonResponse({
    monitorId,
    maskedLabel,
    kind,
    otpChannel: dispatch.channel,
    delivered: dispatch.delivered,
    expiresInSeconds: 600,
  });
}

async function handleVerifyOtp(request: Request, env: Env): Promise<Response> {
  const body = (await request.json().catch(() => null)) as {
    deviceId?: string;
    monitorId?: string;
    code?: string;
  } | null;

  const deviceId = body?.deviceId?.trim() ?? "";
  const monitorId = body?.monitorId?.trim() ?? "";
  const code = body?.code?.trim() ?? "";

  if (!deviceId || !monitorId || !/^\d{6}$/.test(code)) {
    return jsonResponse({ error: "Enter the 6-digit verification code." }, 400);
  }

  const item = await env.MONITOR_DB.prepare(
    "SELECT * FROM monitored_items WHERE id = ? AND device_id = ?",
  )
    .bind(monitorId, deviceId)
    .first<MonitoredRow>();

  if (!item) {
    return jsonResponse({ error: "Monitoring entry not found." }, 404);
  }

  const challenge = await env.MONITOR_DB.prepare(
    "SELECT * FROM otp_challenges WHERE monitor_id = ? ORDER BY created_at DESC LIMIT 1",
  )
    .bind(monitorId)
    .first<OtpRow>();

  if (!challenge) {
    return jsonResponse({ error: "No active verification code. Request a new one." }, 400);
  }
  if (challenge.attempts >= 5) {
    return jsonResponse({ error: "Too many incorrect attempts. Please request a new code." }, 429);
  }
  if (new Date(challenge.expires_at).getTime() < Date.now()) {
    return jsonResponse({ error: "That code expired. Please request a new one." }, 410);
  }

  const candidateHash = await sha256Hex(`${monitorId}:${code}`);
  const match = await timingSafeEqual(candidateHash, challenge.code_hash);
  if (!match) {
    await env.MONITOR_DB.prepare(
      "UPDATE otp_challenges SET attempts = attempts + 1 WHERE id = ?",
    )
      .bind(challenge.id)
      .run();
    return jsonResponse({ error: "Incorrect code. Please double-check and try again." }, 400);
  }

  await env.MONITOR_DB.prepare(
    "DELETE FROM otp_challenges WHERE monitor_id = ?",
  )
    .bind(monitorId)
    .run();

  const rawValue = await decryptIdentifier(
    item.value_encrypted,
    env.MONITOR_ENCRYPTION_KEY,
  );
  const lookup = await checkBreaches(env, item.kind, rawValue);
  const checkedAt = new Date().toISOString();

  await env.MONITOR_DB.prepare(
    `UPDATE monitored_items
     SET verified = 1, last_checked_at = ?, last_breaches_json = ?
     WHERE id = ?`,
  )
    .bind(checkedAt, JSON.stringify(lookup.breaches), monitorId)
    .run();

  return jsonResponse({
    id: item.id,
    kind: item.kind,
    maskedLabel: item.masked_label,
    verified: true,
    breaches: lookup.breaches,
    lastCheckedAt: checkedAt,
  });
}

async function handleList(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const deviceId = url.searchParams.get("deviceId")?.trim() ?? "";
  if (deviceId.length < 8) {
    return jsonResponse({ error: "Missing deviceId." }, 400);
  }

  const result = await env.MONITOR_DB.prepare(
    `SELECT id, kind, masked_label, verified, last_checked_at, last_breaches_json, created_at
     FROM monitored_items
     WHERE device_id = ? AND verified = 1
     ORDER BY created_at DESC`,
  )
    .bind(deviceId)
    .all<Omit<MonitoredRow, "device_id" | "value_encrypted">>();

  const items = (result.results ?? []).map((row) => ({
    id: row.id,
    kind: row.kind,
    maskedLabel: row.masked_label,
    verified: row.verified === 1,
    lastCheckedAt: row.last_checked_at,
    breaches: parseBreachesJson(row.last_breaches_json),
    createdAt: row.created_at,
  }));

  return jsonResponse({ items });
}

async function handleDelete(
  request: Request,
  env: Env,
  monitorId: string,
): Promise<Response> {
  const url = new URL(request.url);
  const deviceId = url.searchParams.get("deviceId")?.trim() ?? "";
  if (!monitorId || deviceId.length < 8) {
    return jsonResponse({ error: "Missing id or deviceId." }, 400);
  }

  await env.MONITOR_DB.prepare(
    "DELETE FROM otp_challenges WHERE monitor_id = ?",
  )
    .bind(monitorId)
    .run();

  const deleted = await env.MONITOR_DB.prepare(
    "DELETE FROM monitored_items WHERE id = ? AND device_id = ?",
  )
    .bind(monitorId, deviceId)
    .run();

  if ((deleted.meta?.changes ?? 0) === 0) {
    return jsonResponse({ error: "Monitoring entry not found." }, 404);
  }
  return jsonResponse({ deleted: true, id: monitorId });
}

async function handleRegisterPushToken(
  request: Request,
  env: Env,
): Promise<Response> {
  const body = (await request.json().catch(() => null)) as {
    deviceId?: string;
    platform?: string;
    pushToken?: string;
  } | null;

  const deviceId = body?.deviceId?.trim() ?? "";
  const platform =
    body?.platform === "ios"
      ? "ios"
      : body?.platform === "android"
        ? "android"
        : null;
  const pushToken = body?.pushToken?.trim() ?? "";

  if (deviceId.length < 8 || !platform || pushToken.length < 10) {
    return jsonResponse({ error: "Invalid push token registration." }, 400);
  }

  await env.MONITOR_DB.prepare(
    `INSERT INTO device_push_tokens (device_id, platform, push_token, updated_at)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(device_id) DO UPDATE SET
       platform = excluded.platform,
       push_token = excluded.push_token,
       updated_at = excluded.updated_at`,
  )
    .bind(deviceId, platform, pushToken, new Date().toISOString())
    .run();

  return jsonResponse({ registered: true });
}

async function runScheduledChecks(env: Env): Promise<void> {
  if (!env.MONITOR_ENCRYPTION_KEY) {
    console.error(JSON.stringify({ event: "cron_skipped_missing_key" }));
    return;
  }

  // Clean expired OTP rows and stale family invites/rate-limit windows first.
  await env.MONITOR_DB.prepare(
    "DELETE FROM otp_challenges WHERE expires_at < ?",
  )
    .bind(new Date().toISOString())
    .run();
  await cleanupExpiredFamilyRecords(env);

  // Gentle batch of 20 items per run to respect HIBP Core 10 RPM cap.
  const rows = await env.MONITOR_DB.prepare(
    `SELECT * FROM monitored_items
     WHERE verified = 1
     ORDER BY COALESCE(last_checked_at, '') ASC
     LIMIT 20`,
  ).all<MonitoredRow>();

  for (const row of rows.results ?? []) {
    try {
      const rawValue = await decryptIdentifier(
        row.value_encrypted,
        env.MONITOR_ENCRYPTION_KEY,
      );
      const lookup = await checkBreaches(env, row.kind, rawValue);
      if (lookup.rateLimited) {
        console.log(JSON.stringify({ event: "cron_rate_limited" }));
        break;
      }

      const previous = new Set(parseBreachesJson(row.last_breaches_json));
      const newBreaches = lookup.breaches.filter((name) => !previous.has(name));

      await env.MONITOR_DB.prepare(
        `UPDATE monitored_items
         SET last_checked_at = ?, last_breaches_json = ?
         WHERE id = ?`,
      )
        .bind(new Date().toISOString(), JSON.stringify(lookup.breaches), row.id)
        .run();

      if (newBreaches.length > 0) {
        const tokenRow = await env.MONITOR_DB.prepare(
          "SELECT platform, push_token FROM device_push_tokens WHERE device_id = ?",
        )
          .bind(row.device_id)
          .first<{ platform: "ios" | "android"; push_token: string }>();

        if (tokenRow) {
          await sendPushAlert(
            env,
            tokenRow.platform,
            tokenRow.push_token,
            row.masked_label,
            newBreaches,
          );
        }
      }
    } catch (err) {
      console.error(
        JSON.stringify({
          event: "cron_item_error",
          id: row.id,
          error: err instanceof Error ? err.message : "unknown",
        }),
      );
    }
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const path = url.pathname;

    try {
      if (request.method === "GET" && path === "/health") {
        return jsonResponse({
          ok: true,
          service: "linksniff-monitor",
          provider: env.BREACH_PROVIDER || "mock",
        });
      }
      if (request.method === "POST" && path === "/monitor/start") {
        return await handleStartOtp(request, env);
      }
      if (request.method === "POST" && path === "/monitor/verify") {
        return await handleVerifyOtp(request, env);
      }
      if (request.method === "GET" && path === "/monitor/list") {
        return await handleList(request, env);
      }
      if (request.method === "POST" && path === "/monitor/push-token") {
        return await handleRegisterPushToken(request, env);
      }
      if (request.method === "POST" && path === "/family/invite") {
        return await handleFamilyInvite(request, env, jsonResponse, verifyProAccess);
      }
      if (request.method === "POST" && path === "/family/join") {
        return await handleFamilyJoin(request, env, jsonResponse);
      }
      if (request.method === "GET" && path === "/family/status") {
        return await handleFamilyStatus(request, env, jsonResponse);
      }
      if (request.method === "POST" && path === "/family/remove-member") {
        return await handleFamilyRemoveMember(request, env, jsonResponse);
      }
      if (request.method === "POST" && path === "/family/revoke-invite") {
        return await handleFamilyRevokeInvite(request, env, jsonResponse);
      }
      if (request.method === "POST" && path === "/family/leave") {
        return await handleFamilyLeave(request, env, jsonResponse);
      }
      if (request.method === "POST" && path === "/expand") {
        return await handleExpandUrl(request, env, jsonResponse);
      }
      const deleteMatch = path.match(/^\/monitor\/([^/]+)$/);
      if (request.method === "DELETE" && deleteMatch) {
        return await handleDelete(request, env, deleteMatch[1]);
      }

      return jsonResponse({ error: "Not found" }, 404);
    } catch (err) {
      console.error(
        JSON.stringify({
          event: "worker_error",
          path,
          method: request.method,
          error: err instanceof Error ? err.message : "unknown",
        }),
      );
      return jsonResponse({ error: "Internal server error" }, 500);
    }
  },

  async scheduled(
    _controller: ScheduledController,
    env: Env,
    ctx: ExecutionContext,
  ): Promise<void> {
    ctx.waitUntil(runScheduledChecks(env));
  },
};
