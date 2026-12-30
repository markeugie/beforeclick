import { sha256Hex } from "./crypto";
import { Env } from "./providers";

const KNOWN_SHORTENERS = new Set([
  "bit.ly",
  "tinyurl.com",
  "t.co",
  "rb.gy",
  "is.gd",
  "v.gd",
  "cutt.ly",
  "goo.gl",
  "ow.ly",
  "shorturl.at",
  "buff.ly",
  "rebrand.ly",
  "tiny.cc",
  "t.ly",
  "lnkd.in",
  "trib.al",
]);

const MAX_HOPS = 5;
const RATE_WINDOW_MS = 15 * 60 * 1000;
const MAX_REQUESTS_PER_WINDOW = 30;

type JsonResponder = (body: unknown, status?: number) => Response;

function isPrivateOrLocalHost(rawHost: string): boolean {
  const host = rawHost.trim().toLowerCase().replace(/^\[|\]$/g, "");
  if (
    !host ||
    host === "localhost" ||
    host.endsWith(".localhost") ||
    host.endsWith(".local") ||
    host.endsWith(".internal") ||
    host === "0.0.0.0" ||
    host === "::1" ||
    host.startsWith("fc") ||
    host.startsWith("fd") ||
    host.startsWith("fe80:")
  ) {
    return true;
  }
  const ipv4 = host.match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
  if (ipv4) {
    const a = Number(ipv4[1]);
    const b = Number(ipv4[2]);
    if (a === 10 || a === 127 || a === 0) return true;
    if (a === 169 && b === 254) return true;
    if (a === 172 && b >= 16 && b <= 31) return true;
    if (a === 192 && b === 168) return true;
    if (a === 100 && b >= 64 && b <= 127) return true;
  }
  return false;
}

function isKnownShortener(host: string): boolean {
  const normalized = host.toLowerCase().replace(/^www\./, "");
  return KNOWN_SHORTENERS.has(normalized);
}

async function checkExpandRateLimit(env: Env, request: Request): Promise<boolean> {
  const ip = request.headers.get("CF-Connecting-IP") || "unknown";
  const key = await sha256Hex(`expand:${ip}`);
  const nowIso = new Date().toISOString();

  const row = await env.MONITOR_DB.prepare(
    "SELECT attempts, window_start FROM family_join_attempts WHERE attempt_key = ?",
  )
    .bind(key)
    .first<{ attempts: number; window_start: string }>();

  if (!row || Date.now() - new Date(row.window_start).getTime() >= RATE_WINDOW_MS) {
    await env.MONITOR_DB.prepare(
      `INSERT INTO family_join_attempts (attempt_key, attempts, window_start)
       VALUES (?, 1, ?)
       ON CONFLICT(attempt_key) DO UPDATE SET
         attempts = 1,
         window_start = excluded.window_start`,
    )
      .bind(key, nowIso)
      .run();
    return true;
  }

  if (row.attempts >= MAX_REQUESTS_PER_WINDOW) {
    return false;
  }

  await env.MONITOR_DB.prepare(
    "UPDATE family_join_attempts SET attempts = attempts + 1 WHERE attempt_key = ?",
  )
    .bind(key)
    .run();
  return true;
}

/**
 * Expands known URL shorteners remotely via HEAD (manual redirect) so the
 * user's phone never exposes its IP address to the destination server.
 */
export async function handleExpandUrl(
  request: Request,
  env: Env,
  jsonResponse: JsonResponder,
): Promise<Response> {
  if (!(await checkExpandRateLimit(env, request))) {
    return jsonResponse({ error: "Too many expand requests. Please try again shortly." }, 429);
  }

  const body = (await request.json().catch(() => null)) as { url?: string } | null;
  const rawUrl = body?.url?.trim() ?? "";
  if (!rawUrl || rawUrl.length > 2048) {
    return jsonResponse({ error: "Missing or invalid URL." }, 400);
  }

  let currentUri: URL;
  try {
    currentUri = new URL(rawUrl);
  } catch {
    return jsonResponse({ error: "Invalid URL." }, 400);
  }

  if (currentUri.protocol !== "http:" && currentUri.protocol !== "https:") {
    return jsonResponse({ error: "Only http/https URLs are supported." }, 400);
  }

  if (!isKnownShortener(currentUri.hostname) || isPrivateOrLocalHost(currentUri.hostname)) {
    return jsonResponse({
      expanded: false,
      finalUrl: currentUri.toString(),
      redirectChain: [currentUri.toString()],
      blockedPrivateTarget: isPrivateOrLocalHost(currentUri.hostname),
    });
  }

  const chain: string[] = [currentUri.toString()];
  const seen = new Set<string>([currentUri.toString()]);
  let nonWebWarning: string | null = null;
  let blockedPrivateTarget = false;

  for (let i = 0; i < MAX_HOPS; i++) {
    if (isPrivateOrLocalHost(currentUri.hostname)) {
      blockedPrivateTarget = true;
      break;
    }

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 2500);
    let response: Response;
    try {
      response = await fetch(currentUri.toString(), {
        method: "HEAD",
        redirect: "manual",
        signal: controller.signal,
        headers: {
          "User-Agent": "LinkSniff-RedirectCheck/1.0",
        },
      });
    } catch {
      break;
    } finally {
      clearTimeout(timer);
    }

    const status = response.status;
    const location = response.headers.get("location");
    if (status < 300 || status >= 400 || !location) {
      break;
    }

    let nextUri: URL;
    try {
      nextUri = new URL(location, currentUri);
    } catch {
      break;
    }

    if (nextUri.protocol !== "http:" && nextUri.protocol !== "https:") {
      nonWebWarning = `Redirects to non-web scheme: ${nextUri.protocol.replace(":", "")}`;
      break;
    }

    if (isPrivateOrLocalHost(nextUri.hostname)) {
      currentUri = nextUri;
      chain.push(currentUri.toString());
      blockedPrivateTarget = true;
      break;
    }

    const nextStr = nextUri.toString();
    if (seen.has(nextStr)) {
      nonWebWarning = `Detected a redirect loop on ${nextUri.hostname}.`;
      break;
    }
    seen.add(nextStr);
    currentUri = nextUri;
    chain.push(nextStr);

    // Stop once we land outside known shorteners — never probe the final site!
    if (!isKnownShortener(currentUri.hostname)) {
      break;
    }
  }

  return jsonResponse({
    expanded: chain.length > 1,
    finalUrl: currentUri.toString(),
    redirectChain: chain,
    nonWebWarning,
    blockedPrivateTarget,
  });
}
