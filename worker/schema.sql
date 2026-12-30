-- LinkSniff Breach Monitor D1 Schema
-- Run locally:  npx wrangler d1 execute linksniff-monitor --local --file=./schema.sql
-- Run remotely: npx wrangler d1 execute linksniff-monitor --remote --file=./schema.sql

CREATE TABLE IF NOT EXISTS device_push_tokens (
  device_id TEXT PRIMARY KEY,
  platform TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  push_token TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS monitored_items (
  id TEXT PRIMARY KEY,
  device_id TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('email', 'phone')),
  value_encrypted TEXT NOT NULL,
  value_hash TEXT NOT NULL,
  masked_label TEXT NOT NULL,
  verified INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
  last_checked_at TEXT,
  last_breaches_json TEXT NOT NULL DEFAULT '[]',
  created_at TEXT NOT NULL,
  UNIQUE(device_id, value_hash)
);

CREATE INDEX IF NOT EXISTS idx_monitored_verified_checked
  ON monitored_items (verified, last_checked_at);

CREATE INDEX IF NOT EXISTS idx_monitored_device
  ON monitored_items (device_id);

CREATE TABLE IF NOT EXISTS otp_challenges (
  id TEXT PRIMARY KEY,
  monitor_id TEXT NOT NULL,
  code_hash TEXT NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0,
  expires_at TEXT NOT NULL,
  created_at TEXT NOT NULL,
  FOREIGN KEY (monitor_id) REFERENCES monitored_items(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_otp_monitor
  ON otp_challenges (monitor_id);

CREATE INDEX IF NOT EXISTS idx_otp_expires
  ON otp_challenges (expires_at);

-- Family Sharing (short 6-character invite codes, zero account required)
CREATE TABLE IF NOT EXISTS family_groups (
  id TEXT PRIMARY KEY,
  owner_device_id TEXT NOT NULL UNIQUE,
  owner_token_hash TEXT NOT NULL,
  plan_id TEXT NOT NULL DEFAULT 'com.app.linksniff.pro.family',
  max_members INTEGER NOT NULL DEFAULT 5 CHECK (max_members BETWEEN 2 AND 10),
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS family_invites (
  code TEXT PRIMARY KEY,
  group_id TEXT NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  FOREIGN KEY (group_id) REFERENCES family_groups(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_family_invites_group
  ON family_invites (group_id);

CREATE INDEX IF NOT EXISTS idx_family_invites_expires
  ON family_invites (expires_at);

CREATE TABLE IF NOT EXISTS family_members (
  id TEXT PRIMARY KEY,
  group_id TEXT NOT NULL,
  member_device_id TEXT NOT NULL UNIQUE,
  member_token_hash TEXT NOT NULL,
  member_label TEXT NOT NULL,
  platform TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
  joined_at TEXT NOT NULL,
  FOREIGN KEY (group_id) REFERENCES family_groups(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_family_members_group
  ON family_members (group_id);

CREATE TABLE IF NOT EXISTS family_join_attempts (
  attempt_key TEXT PRIMARY KEY,
  attempts INTEGER NOT NULL DEFAULT 0,
  window_start TEXT NOT NULL
);
