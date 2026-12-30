export interface Env {
  MONITOR_DB: D1Database;
  BREACH_PROVIDER: string;
  HIBP_USER_AGENT: string;
  REQUIRE_PRO_HEADER: string;
  // Set via `wrangler secret put`:
  MONITOR_ENCRYPTION_KEY: string;
  HIBP_API_KEY?: string;
  RESEND_API_KEY?: string;
  OTP_FROM_EMAIL?: string;
  PUSH_WEBHOOK_URL?: string;
  PUSH_WEBHOOK_SECRET?: string;
}

export type IdentifierKind = "email" | "phone";

export interface BreachLookupResult {
  breaches: string[];
  rateLimited?: boolean;
}

export async function checkBreaches(
  env: Env,
  kind: IdentifierKind,
  rawValue: string,
): Promise<BreachLookupResult> {
  const provider = (env.BREACH_PROVIDER || "mock").toLowerCase();

  if (provider === "mock") {
    const normalized = rawValue.toLowerCase();
    if (normalized.includes("leaked") || normalized.includes("test-breach")) {
      return { breaches: ["SampleDemoBreach2024"] };
    }
    return { breaches: [] };
  }

  if (provider === "hibp") {
    if (!env.HIBP_API_KEY) {
      throw new Error("HIBP_API_KEY secret is not configured.");
    }
    // HIBP v3 accepts email addresses and international phone numbers (E.164).
    const account = encodeURIComponent(rawValue);
    const url = `https://haveibeenpwned.com/api/v3/breachedaccount/${account}?truncateResponse=true`;
    const response = await fetch(url, {
      method: "GET",
      headers: {
        "hibp-api-key": env.HIBP_API_KEY,
        "user-agent": env.HIBP_USER_AGENT || "LinkSniff-Monitor",
        accept: "application/json",
      },
    });

    if (response.status === 404) {
      return { breaches: [] };
    }
    if (response.status === 429) {
      return { breaches: [], rateLimited: true };
    }
    if (!response.ok) {
      console.error(
        JSON.stringify({
          event: "hibp_error",
          kind,
          status: response.status,
        }),
      );
      throw new Error(`HIBP lookup failed with HTTP ${response.status}`);
    }

    const body = (await response.json()) as Array<{ Name?: string }>;
    const names = Array.isArray(body)
      ? body
          .map((item) => item?.Name)
          .filter((n): n is string => typeof n === "string" && n.length > 0)
      : [];
    return { breaches: names };
  }

  throw new Error(`Unsupported BREACH_PROVIDER: ${provider}`);
}

/**
 * Sends a 6-digit ownership verification code.
 * Uses Resend when RESEND_API_KEY is configured (email); logs metadata in mock
 * mode for local development (never returns the code in production HTTP JSON).
 */
export async function sendOtp(
  env: Env,
  kind: IdentifierKind,
  rawValue: string,
  code: string,
): Promise<{ delivered: boolean; channel: string }> {
  if (kind === "email" && env.RESEND_API_KEY) {
    const from = env.OTP_FROM_EMAIL || "LinkSniff <alerts@linksniff.app>";
    const response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${env.RESEND_API_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        from,
        to: [rawValue],
        subject: "Your LinkSniff verification code",
        text:
          `Your 6-digit LinkSniff Breach Alerts code is: ${code}\n\n` +
          `This code expires in 10 minutes. If you didn't request this, you can safely ignore it.`,
      }),
    });
    if (!response.ok) {
      console.error(
        JSON.stringify({ event: "otp_email_failed", status: response.status }),
      );
      return { delivered: false, channel: "email" };
    }
    return { delivered: true, channel: "email" };
  }

  // Dev / pre-provider mode: log non-PII diagnostic only.
  console.log(
    JSON.stringify({
      event: "otp_dev_dispatch",
      kind,
      providerConfigured: false,
      note: "Configure RESEND_API_KEY (email) or SMS provider to send live OTPs.",
      devCode: (env.BREACH_PROVIDER || "mock") === "mock" ? code : undefined,
    }),
  );
  return { delivered: (env.BREACH_PROVIDER || "mock") === "mock", channel: "dev" };
}

/**
 * Dispatches a push notification alert when new breaches are discovered.
 * Wire PUSH_WEBHOOK_URL (APNs/FCM relay or Firebase Admin bridge) via
 * `wrangler secret put` once push certificates are enabled in the mobile apps.
 */
export async function sendPushAlert(
  env: Env,
  platform: "ios" | "android",
  pushToken: string,
  maskedLabel: string,
  newBreaches: string[],
): Promise<boolean> {
  if (!env.PUSH_WEBHOOK_URL) {
    console.log(
      JSON.stringify({
        event: "push_alert_pending_config",
        platform,
        breachCount: newBreaches.length,
        maskedLabel,
      }),
    );
    return false;
  }

  const headers: Record<string, string> = {
    "Content-Type": "application/json",
  };
  if (env.PUSH_WEBHOOK_SECRET) {
    headers["X-LinkSniff-Secret"] = env.PUSH_WEBHOOK_SECRET;
  }

  const response = await fetch(env.PUSH_WEBHOOK_URL, {
    method: "POST",
    headers,
    body: JSON.stringify({
      platform,
      pushToken,
      title: "Sniffy spotted a new data breach",
      body: `${maskedLabel} appeared in ${newBreaches.length} new breach${newBreaches.length === 1 ? "" : "es"} (${newBreaches.slice(0, 2).join(", ")}). Open LinkSniff for calm steps to stay safe.`,
      breaches: newBreaches,
    }),
  });

  if (!response.ok) {
    console.error(
      JSON.stringify({
        event: "push_alert_failed",
        platform,
        status: response.status,
      }),
    );
    return false;
  }
  return true;
}
