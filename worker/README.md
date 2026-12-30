# LinkSniff Breach Monitor Worker

Companion Cloudflare Worker for **Phase 2** opt-in email & phone breach monitoring with **push notification alerts**.

## Quick Deploy

```bash
cd worker

# 1. Create the D1 database and paste the returned database_id into wrangler.jsonc
npx wrangler d1 create linksniff-monitor

# 2. Apply schema (local dev and remote prod)
npx wrangler d1 execute linksniff-monitor --local --file=./schema.sql
npx wrangler d1 execute linksniff-monitor --remote --file=./schema.sql

# 3. Set required encryption key (32 random bytes, base64)
openssl rand -base64 32 | npx wrangler secret put MONITOR_ENCRYPTION_KEY

# 4. Deploy (starts safely in BREACH_PROVIDER="mock" mode for free testing)
npx wrangler deploy
```

## Testing for Free With HIBP's Official Test Key

Before purchasing a paid HIBP subscription, you can test live HIBP requests using HIBP's universal test key (`00000000000000000000000000000000`).  
It **only** works for accounts on `@hibp-integration-tests.com` (for example `account-exists@hibp-integration-tests.com` and `multiple-breaches@hibp-integration-tests.com`). Real emails and phone numbers require a paid key.

```bash
# In the Flutter app, test Personal/Family + free live HIBP test mode:
flutter run \
  --dart-define=FORCE_PRO=true \
  --dart-define=FORCE_PRO_PLAN=family \
  --dart-define=MONITOR_TEST_MODE=true
```

*(Swap `FORCE_PRO_PLAN=personal` to verify the 1-item cap, or omit `FORCE_PRO` to test the Free plan upsell.)*

## Switching to Live Have I Been Pwned (Paid Core API)

HIBP's **Pwned Passwords** API (used in Phase 1) is free for commercial use.  
HIBP's **Breached Account** API (used here for email/phone monitoring) requires a paid subscription (`Core 1` starts around US$5.29/mo):

```bash
npx wrangler secret put HIBP_API_KEY
```

Then set `"BREACH_PROVIDER": "hibp"` in `wrangler.jsonc` and redeploy.

## Optional Secrets

- `RESEND_API_KEY` + `OTP_FROM_EMAIL`: Send live 6-digit email OTP verification codes.
- `PUSH_WEBHOOK_URL` + `PUSH_WEBHOOK_SECRET`: Relay push alerts to APNs / FCM when the weekly Cron (`0 2 * * 1`) discovers a new breach.
- Set `"REQUIRE_PRO_HEADER": "true"` once App Store Server API / Google Play Developer API receipt validation is added inside `verifyProAccess()` in `src/index.ts`.
