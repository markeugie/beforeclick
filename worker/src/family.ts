import { sha256Hex, timingSafeEqual } from "./crypto";
import { Env } from "./providers";

// 32-char unambiguous alphabet (no 0/O/1/I) => 32^6 = 1,073,741,824 codes.
const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const CODE_LENGTH = 6;
const INVITE_TTL_MS = 7 * 24 * 60 * 60 * 1000;
const RATE_WINDOW_MS = 15 * 60 * 1000;
const MAX_FAILED_JOIN_ATTEMPTS = 10;
const DEFAULT_FAMILY_PLAN_ID = "com.app.linksniff.pro.family";
const DEFAULT_MAX_MEMBERS = 5;

interface FamilyGroupRow {
  id: string;
  owner_device_id: string;
  owner_token_hash: string;
  plan_id: string;
  max_members: number;
  status: "active" | "inactive";
  created_at: string;
  updated_at: string;
}

interface FamilyInviteRow {
  code: string;
  group_id: string;
  created_at: string;
  expires_at: string;
}

interface FamilyMemberRow {
  id: string;
  group_id: string;
  member_device_id: string;
  member_token_hash: string;
  member_label: string;
  platform: "ios" | "android";
  joined_at: string;
}

interface AttemptRow {
  attempt_key: string;
  attempts: number;
  window_start: string;
}

type JsonResponder = (body: unknown, status?: number) => Response;
type ProVerifier = (request: Request, env: Env) => boolean;

function generateOpaqueToken(): string {
  const bytes = new Uint8Array(24);
  crypto.getRandomValues(bytes);
  return Array.from(bytes)
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function generateShortInviteCode(): string {
  // Rejection-free since CODE_ALPHABET.length === 32 (divides 256 evenly).
  const bytes = new Uint8Array(CODE_LENGTH);
  crypto.getRandomValues(bytes);
  let out = "";
  for (let i = 0; i < CODE_LENGTH; i++) {
    out += CODE_ALPHABET[bytes[i] & 31];
  }
  return out;
}

export function normalizeInviteCode(raw: string): string | null {
  const cleaned = raw.trim().toUpperCase().replace(/[\s\-_]/g, "");
  if (cleaned.length !== CODE_LENGTH) return null;
  for (let i = 0; i < cleaned.length; i++) {
    if (!CODE_ALPHABET.includes(cleaned[i])) return null;
  }
  return cleaned;
}

export function formatInviteCode(code: string): string {
  return `${code.slice(0, 3)}-${code.slice(3, 6)}`;
}

function sanitizeLabel(raw: unknown, fallback: string): string {
  if (typeof raw !== "string") return fallback;
  const cleaned = raw.trim().replace(/\s+/g, " ");
  if (!cleaned) return fallback;
  return cleaned.slice(0, 32);
}

function normalizePlatform(raw: unknown): "ios" | "android" {
  return raw === "ios" ? "ios" : "android";
}

function isValidDeviceId(deviceId: string): boolean {
  return deviceId.length >= 8 && deviceId.length <= 128;
}

async function getAttemptKey(request: Request, deviceId: string): Promise<string> {
  const ip = request.headers.get("CF-Connecting-IP") || "unknown";
  return sha256Hex(`family_join:${ip}:${deviceId}`);
}

async function isRateLimited(env: Env, attemptKey: string): Promise<boolean> {
  const row = await env.MONITOR_DB.prepare(
    "SELECT attempt_key, attempts, window_start FROM family_join_attempts WHERE attempt_key = ?",
  )
    .bind(attemptKey)
    .first<AttemptRow>();
  if (!row) return false;
  const elapsed = Date.now() - new Date(row.window_start).getTime();
  if (elapsed >= RATE_WINDOW_MS) {
    await env.MONITOR_DB.prepare(
      "DELETE FROM family_join_attempts WHERE attempt_key = ?",
    )
      .bind(attemptKey)
      .run();
    return false;
  }
  return row.attempts >= MAX_FAILED_JOIN_ATTEMPTS;
}

async function recordFailedAttempt(env: Env, attemptKey: string): Promise<void> {
  const nowIso = new Date().toISOString();
  const row = await env.MONITOR_DB.prepare(
    "SELECT attempt_key, attempts, window_start FROM family_join_attempts WHERE attempt_key = ?",
  )
    .bind(attemptKey)
    .first<AttemptRow>();

  if (!row || Date.now() - new Date(row.window_start).getTime() >= RATE_WINDOW_MS) {
    await env.MONITOR_DB.prepare(
      `INSERT INTO family_join_attempts (attempt_key, attempts, window_start)
       VALUES (?, 1, ?)
       ON CONFLICT(attempt_key) DO UPDATE SET
         attempts = 1,
         window_start = excluded.window_start`,
    )
      .bind(attemptKey, nowIso)
      .run();
    return;
  }

  await env.MONITOR_DB.prepare(
    "UPDATE family_join_attempts SET attempts = attempts + 1 WHERE attempt_key = ?",
  )
    .bind(attemptKey)
    .run();
}

async function clearFailedAttempts(env: Env, attemptKey: string): Promise<void> {
  await env.MONITOR_DB.prepare(
    "DELETE FROM family_join_attempts WHERE attempt_key = ?",
  )
    .bind(attemptKey)
    .run();
}

async function loadMembers(env: Env, groupId: string) {
  const result = await env.MONITOR_DB.prepare(
    `SELECT id, member_label, platform, joined_at
     FROM family_members
     WHERE group_id = ?
     ORDER BY joined_at ASC`,
  )
    .bind(groupId)
    .all<{
      id: string;
      member_label: string;
      platform: "ios" | "android";
      joined_at: string;
    }>();

  return (result.results ?? []).map((row) => ({
    id: row.id,
    label: row.member_label,
    platform: row.platform,
    joinedAt: row.joined_at,
  }));
}

async function loadActiveInvite(env: Env, groupId: string): Promise<FamilyInviteRow | null> {
  const nowIso = new Date().toISOString();
  const row = await env.MONITOR_DB.prepare(
    `SELECT code, group_id, created_at, expires_at
     FROM family_invites
     WHERE group_id = ? AND expires_at > ?
     ORDER BY created_at DESC
     LIMIT 1`,
  )
    .bind(groupId, nowIso)
    .first<FamilyInviteRow>();
  return row ?? null;
}

async function mintUniqueInvite(env: Env, groupId: string): Promise<FamilyInviteRow> {
  const now = Date.now();
  const createdAt = new Date(now).toISOString();
  const expiresAt = new Date(now + INVITE_TTL_MS).toISOString();

  // Remove stale invites for this group (and globally expired rows opportunistically).
  await env.MONITOR_DB.prepare(
    "DELETE FROM family_invites WHERE group_id = ? OR expires_at <= ?",
  )
    .bind(groupId, createdAt)
    .run();

  for (let attempt = 0; attempt < 8; attempt++) {
    const code = generateShortInviteCode();
    try {
      await env.MONITOR_DB.prepare(
        `INSERT INTO family_invites (code, group_id, created_at, expires_at)
         VALUES (?, ?, ?, ?)`,
      )
        .bind(code, groupId, createdAt, expiresAt)
        .run();
      return { code, group_id: groupId, created_at: createdAt, expires_at: expiresAt };
    } catch {
      // Collision on primary key — retry with a fresh random code.
    }
  }
  throw new Error("Could not generate a unique family invite code.");
}

async function verifyOwnerGroup(
  env: Env,
  deviceId: string,
  ownerToken: string,
): Promise<FamilyGroupRow | null> {
  if (!isValidDeviceId(deviceId) || ownerToken.length < 16) return null;
  const group = await env.MONITOR_DB.prepare(
    "SELECT * FROM family_groups WHERE owner_device_id = ? AND status = 'active'",
  )
    .bind(deviceId)
    .first<FamilyGroupRow>();
  if (!group) return null;
  const candidateHash = await sha256Hex(ownerToken);
  const ok = await timingSafeEqual(candidateHash, group.owner_token_hash);
  return ok ? group : null;
}

export async function handleFamilyInvite(
  request: Request,
  env: Env,
  jsonResponse: JsonResponder,
  verifyProAccess: ProVerifier,
): Promise<Response> {
  if (!verifyProAccess(request, env)) {
    return jsonResponse(
      { error: "Active Sniffy Family subscription required to create invite codes." },
      403,
    );
  }

  const body = (await request.json().catch(() => null)) as {
    deviceId?: string;
    ownerToken?: string;
    regenerate?: boolean;
  } | null;

  const deviceId = body?.deviceId?.trim() ?? "";
  const providedOwnerToken = body?.ownerToken?.trim() ?? "";
  const regenerate = body?.regenerate === true;

  if (!isValidDeviceId(deviceId)) {
    return jsonResponse({ error: "Invalid deviceId." }, 400);
  }

  // Throttle invite creation/regeneration per IP to prevent D1 spam.
  const ip = request.headers.get("CF-Connecting-IP") || "unknown";
  const inviteAttemptKey = await sha256Hex(`family_invite:${ip}`);
  if (await isRateLimited(env, inviteAttemptKey)) {
    return jsonResponse(
      { error: "Too many invite code requests. Please wait 15 minutes and try again." },
      429,
    );
  }
  await recordFailedAttempt(env, inviteAttemptKey);

  // Ensure a device isn't currently a member of someone else's family.
  const membership = await env.MONITOR_DB.prepare(
    "SELECT id FROM family_members WHERE member_device_id = ?",
  )
    .bind(deviceId)
    .first<{ id: string }>();
  if (membership) {
    return jsonResponse(
      { error: "Leave your current family plan before creating your own invite code." },
      409,
    );
  }

  let group = await env.MONITOR_DB.prepare(
    "SELECT * FROM family_groups WHERE owner_device_id = ?",
  )
    .bind(deviceId)
    .first<FamilyGroupRow>();

  let returnedOwnerToken: string | undefined;

  if (!group) {
    const nowIso = new Date().toISOString();
    const newGroupId = crypto.randomUUID();
    const newOwnerToken = generateOpaqueToken();
    const ownerTokenHash = await sha256Hex(newOwnerToken);

    await env.MONITOR_DB.prepare(
      `INSERT INTO family_groups
        (id, owner_device_id, owner_token_hash, plan_id, max_members, status, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, 'active', ?, ?)`,
    )
      .bind(
        newGroupId,
        deviceId,
        ownerTokenHash,
        DEFAULT_FAMILY_PLAN_ID,
        DEFAULT_MAX_MEMBERS,
        nowIso,
        nowIso,
      )
      .run();

    group = {
      id: newGroupId,
      owner_device_id: deviceId,
      owner_token_hash: ownerTokenHash,
      plan_id: DEFAULT_FAMILY_PLAN_ID,
      max_members: DEFAULT_MAX_MEMBERS,
      status: "active",
      created_at: nowIso,
      updated_at: nowIso,
    };
    returnedOwnerToken = newOwnerToken;
  } else {
    const candidateHash = await sha256Hex(providedOwnerToken);
    const validOwner =
      providedOwnerToken.length >= 16 &&
      (await timingSafeEqual(candidateHash, group.owner_token_hash));
    if (!validOwner) {
      return jsonResponse(
        { error: "Could not verify ownership of this family group." },
        403,
      );
    }
    if (group.status !== "active") {
      await env.MONITOR_DB.prepare(
        "UPDATE family_groups SET status = 'active', updated_at = ? WHERE id = ?",
      )
        .bind(new Date().toISOString(), group.id)
        .run();
      group = { ...group, status: "active" };
    }
  }

  let invite = regenerate ? null : await loadActiveInvite(env, group.id);
  if (!invite) {
    invite = await mintUniqueInvite(env, group.id);
  }

  const members = await loadMembers(env, group.id);

  console.log(
    JSON.stringify({
      event: "family_invite_ready",
      groupId: group.id,
      regenerated: regenerate,
      memberCount: 1 + members.length,
    }),
  );

  return jsonResponse({
    role: "owner",
    active: true,
    groupId: group.id,
    planId: group.plan_id,
    maxMembers: group.max_members,
    memberCount: 1 + members.length,
    code: invite.code,
    formattedCode: formatInviteCode(invite.code),
    expiresAt: invite.expires_at,
    ownerToken: returnedOwnerToken,
    members,
  });
}

export async function handleFamilyJoin(
  request: Request,
  env: Env,
  jsonResponse: JsonResponder,
): Promise<Response> {
  const body = (await request.json().catch(() => null)) as {
    deviceId?: string;
    code?: string;
    memberLabel?: string;
    platform?: string;
  } | null;

  const deviceId = body?.deviceId?.trim() ?? "";
  if (!isValidDeviceId(deviceId) || typeof body?.code !== "string") {
    return jsonResponse({ error: "Enter a valid 6-character family code." }, 400);
  }

  const attemptKey = await getAttemptKey(request, deviceId);
  if (await isRateLimited(env, attemptKey)) {
    return jsonResponse(
      { error: "Too many code attempts. Please wait 15 minutes and try again." },
      429,
    );
  }

  const code = normalizeInviteCode(body.code);
  if (!code) {
    await recordFailedAttempt(env, attemptKey);
    return jsonResponse(
      { error: "Family codes are 6 letters or numbers (like K7P-4M9)." },
      400,
    );
  }

  const nowIso = new Date().toISOString();
  const invite = await env.MONITOR_DB.prepare(
    "SELECT code, group_id, created_at, expires_at FROM family_invites WHERE code = ?",
  )
    .bind(code)
    .first<FamilyInviteRow>();

  if (!invite || invite.expires_at <= nowIso) {
    await recordFailedAttempt(env, attemptKey);
    return jsonResponse(
      { error: "That code didn't match or has expired. Ask your family owner for a fresh code." },
      404,
    );
  }

  const group = await env.MONITOR_DB.prepare(
    "SELECT * FROM family_groups WHERE id = ? AND status = 'active'",
  )
    .bind(invite.group_id)
    .first<FamilyGroupRow>();

  if (!group) {
    await recordFailedAttempt(env, attemptKey);
    return jsonResponse(
      { error: "That family plan is no longer active." },
      404,
    );
  }

  if (group.owner_device_id === deviceId) {
    return jsonResponse(
      { error: "You already own this family plan on this phone." },
      409,
    );
  }

  // Prevent joining a second family group without leaving first.
  const existingMembership = await env.MONITOR_DB.prepare(
    "SELECT id, group_id FROM family_members WHERE member_device_id = ?",
  )
    .bind(deviceId)
    .first<{ id: string; group_id: string }>();

  if (existingMembership) {
    return jsonResponse(
      {
        error:
          existingMembership.group_id === group.id
            ? "This phone is already part of this family plan."
            : "This phone is already in another family plan. Leave it first to switch.",
      },
      409,
    );
  }

  // Prevent an existing group owner from silently becoming a member elsewhere.
  const ownsGroup = await env.MONITOR_DB.prepare(
    "SELECT id FROM family_groups WHERE owner_device_id = ? AND status = 'active'",
  )
    .bind(deviceId)
    .first<{ id: string }>();
  if (ownsGroup) {
    return jsonResponse(
      { error: "This phone already hosts a Sniffy Family plan." },
      409,
    );
  }

  const members = await loadMembers(env, group.id);
  if (1 + members.length >= group.max_members) {
    return jsonResponse(
      {
        error: `This family plan is full (${group.max_members}/${group.max_members} members). Ask the owner to free a spot.`,
      },
      409,
    );
  }

  const memberId = crypto.randomUUID();
  const memberToken = generateOpaqueToken();
  const memberTokenHash = await sha256Hex(memberToken);
  const memberLabel = sanitizeLabel(body?.memberLabel, "Family phone");
  const platform = normalizePlatform(body?.platform);

  await env.MONITOR_DB.prepare(
    `INSERT INTO family_members
      (id, group_id, member_device_id, member_token_hash, member_label, platform, joined_at)
     VALUES (?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(
      memberId,
      group.id,
      deviceId,
      memberTokenHash,
      memberLabel,
      platform,
      nowIso,
    )
    .run();

  await clearFailedAttempts(env, attemptKey);

  console.log(
    JSON.stringify({
      event: "family_member_joined",
      groupId: group.id,
      platform,
      memberCount: 2 + members.length,
    }),
  );

  return jsonResponse({
    joined: true,
    role: "member",
    active: true,
    groupId: group.id,
    planId: group.plan_id,
    memberId,
    memberToken,
    memberLabel,
    maxMembers: group.max_members,
    memberCount: 2 + members.length,
  });
}

export async function handleFamilyStatus(
  request: Request,
  env: Env,
  jsonResponse: JsonResponder,
): Promise<Response> {
  const url = new URL(request.url);
  const deviceId = url.searchParams.get("deviceId")?.trim() ?? "";
  if (!isValidDeviceId(deviceId)) {
    return jsonResponse({ error: "Missing deviceId." }, 400);
  }

  const ownerToken = request.headers.get("X-LinkSniff-Owner-Token")?.trim() ?? "";
  const memberToken = request.headers.get("X-LinkSniff-Member-Token")?.trim() ?? "";

  if (ownerToken) {
    const group = await verifyOwnerGroup(env, deviceId, ownerToken);
    if (group) {
      const [invite, members] = await Promise.all([
        loadActiveInvite(env, group.id),
        loadMembers(env, group.id),
      ]);
      return jsonResponse({
        role: "owner",
        active: true,
        groupId: group.id,
        planId: group.plan_id,
        maxMembers: group.max_members,
        memberCount: 1 + members.length,
        invite: invite
          ? {
              code: invite.code,
              formattedCode: formatInviteCode(invite.code),
              expiresAt: invite.expires_at,
            }
          : null,
        members,
      });
    }
  }

  if (memberToken.length >= 16) {
    const member = await env.MONITOR_DB.prepare(
      "SELECT * FROM family_members WHERE member_device_id = ?",
    )
      .bind(deviceId)
      .first<FamilyMemberRow>();

    if (member) {
      const candidateHash = await sha256Hex(memberToken);
      const valid = await timingSafeEqual(candidateHash, member.member_token_hash);
      if (valid) {
        const group = await env.MONITOR_DB.prepare(
          "SELECT * FROM family_groups WHERE id = ? AND status = 'active'",
        )
          .bind(member.group_id)
          .first<FamilyGroupRow>();

        if (group) {
          const countRow = await env.MONITOR_DB.prepare(
            "SELECT COUNT(*) AS cnt FROM family_members WHERE group_id = ?",
          )
            .bind(group.id)
            .first<{ cnt: number }>();
          return jsonResponse({
            role: "member",
            active: true,
            groupId: group.id,
            planId: group.plan_id,
            memberId: member.id,
            memberLabel: member.member_label,
            maxMembers: group.max_members,
            memberCount: 1 + (countRow?.cnt ?? 1),
          });
        }
      }
    }
  }

  return jsonResponse({
    role: "none",
    active: false,
    maxMembers: DEFAULT_MAX_MEMBERS,
    memberCount: 0,
  });
}

export async function handleFamilyRemoveMember(
  request: Request,
  env: Env,
  jsonResponse: JsonResponder,
): Promise<Response> {
  const body = (await request.json().catch(() => null)) as {
    deviceId?: string;
    ownerToken?: string;
    memberId?: string;
  } | null;

  const deviceId = body?.deviceId?.trim() ?? "";
  const ownerToken = body?.ownerToken?.trim() ?? "";
  const memberId = body?.memberId?.trim() ?? "";

  if (!isValidDeviceId(deviceId) || !ownerToken || !memberId) {
    return jsonResponse({ error: "Missing required fields." }, 400);
  }

  const group = await verifyOwnerGroup(env, deviceId, ownerToken);
  if (!group) {
    return jsonResponse({ error: "Could not verify family owner." }, 403);
  }

  const deleted = await env.MONITOR_DB.prepare(
    "DELETE FROM family_members WHERE id = ? AND group_id = ?",
  )
    .bind(memberId, group.id)
    .run();

  if ((deleted.meta?.changes ?? 0) === 0) {
    return jsonResponse({ error: "Family member not found." }, 404);
  }

  const members = await loadMembers(env, group.id);
  return jsonResponse({
    removed: true,
    memberCount: 1 + members.length,
    maxMembers: group.max_members,
    members,
  });
}

export async function handleFamilyRevokeInvite(
  request: Request,
  env: Env,
  jsonResponse: JsonResponder,
): Promise<Response> {
  const body = (await request.json().catch(() => null)) as {
    deviceId?: string;
    ownerToken?: string;
  } | null;

  const deviceId = body?.deviceId?.trim() ?? "";
  const ownerToken = body?.ownerToken?.trim() ?? "";
  const group = await verifyOwnerGroup(env, deviceId, ownerToken);
  if (!group) {
    return jsonResponse({ error: "Could not verify family owner." }, 403);
  }

  await env.MONITOR_DB.prepare(
    "DELETE FROM family_invites WHERE group_id = ?",
  )
    .bind(group.id)
    .run();

  return jsonResponse({ revoked: true });
}

export async function handleFamilyLeave(
  request: Request,
  env: Env,
  jsonResponse: JsonResponder,
): Promise<Response> {
  const body = (await request.json().catch(() => null)) as {
    deviceId?: string;
    memberToken?: string;
  } | null;

  const deviceId = body?.deviceId?.trim() ?? "";
  const memberToken = body?.memberToken?.trim() ?? "";

  if (!isValidDeviceId(deviceId) || memberToken.length < 16) {
    return jsonResponse({ error: "Missing required fields." }, 400);
  }

  const member = await env.MONITOR_DB.prepare(
    "SELECT * FROM family_members WHERE member_device_id = ?",
  )
    .bind(deviceId)
    .first<FamilyMemberRow>();

  if (!member) {
    return jsonResponse({ left: true });
  }

  const candidateHash = await sha256Hex(memberToken);
  const valid = await timingSafeEqual(candidateHash, member.member_token_hash);
  if (!valid) {
    return jsonResponse({ error: "Could not verify membership token." }, 403);
  }

  await env.MONITOR_DB.prepare("DELETE FROM family_members WHERE id = ?")
    .bind(member.id)
    .run();

  return jsonResponse({ left: true });
}

export async function cleanupExpiredFamilyRecords(env: Env): Promise<void> {
  const nowIso = new Date().toISOString();
  const windowCutoff = new Date(Date.now() - RATE_WINDOW_MS).toISOString();
  await Promise.all([
    env.MONITOR_DB.prepare("DELETE FROM family_invites WHERE expires_at <= ?")
      .bind(nowIso)
      .run(),
    env.MONITOR_DB.prepare("DELETE FROM family_join_attempts WHERE window_start <= ?")
      .bind(windowCutoff)
      .run(),
  ]);
}
