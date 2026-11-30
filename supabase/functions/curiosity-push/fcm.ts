// FCM HTTP v1 helpers (no Supabase dependency, so they are unit-testable with `deno test`).

export interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

export interface PushJob {
  token: string;
  title: string;
  teaser: string;
  day: string;
  /** 1 to 3: which push of the day this is (reported back by the app as `attempt`). */
  attempt: number;
}

export interface SendResult {
  sent: number;
  /** Every token whose send failed, with the FCM error status. */
  failed: { token: string; status: string }[];
  /** Subset of `failed` that FCM says will never work again: delete these. */
  invalidTokens: string[];
}

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const TOKEN_URL = "https://oauth2.googleapis.com/token";
const BATCH_SIZE = 50;

/** One entry of FCM's `error.details[]` (only the fields we read). */
export interface FcmErrorDetail {
  errorCode?: string;
  fieldViolations?: { field?: string }[];
}

/**
 * True only when FCM says this registration token is permanently unusable.
 *
 * Deliberately ignores the HTTP status: FCM also answers 404 (NOT_FOUND) for a wrong
 * project_id / misconfigured service account, and trusting it would delete every token.
 * - `UNREGISTERED` (from `details[].errorCode`) is the only unconditional dead-token signal.
 * - `INVALID_ARGUMENT` also fires for a bad payload, so it counts only when the
 *   BadRequest `fieldViolations` point at the token field (`message.token`).
 */
export function isInvalidTokenError(
  errorStatus: string | undefined,
  details: FcmErrorDetail[] = [],
): boolean {
  if (errorStatus === "UNREGISTERED") return true;
  if (errorStatus === "INVALID_ARGUMENT") {
    return details.some((d) =>
      (d.fieldViolations ?? []).some((v) => v.field === "message.token")
    );
  }
  return false;
}

export function buildMessage(job: PushJob): Record<string, unknown> {
  return {
    message: {
      token: job.token,
      notification: { title: job.title, body: job.teaser },
      // The app opens Home and shows the dialog as usual; `attempt` feeds the push_received /
      // push_opened analytics events (FCM data values must be strings).
      data: { day: job.day, attempt: String(job.attempt) },
      apns: { payload: { aps: { sound: "default" } } },
    },
  };
}

function base64Url(input: ArrayBuffer | string): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : new Uint8Array(input);
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToDer(pem: string): ArrayBuffer {
  const body = pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const bin = atob(body);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes.buffer;
}

export async function getAccessToken(
  sa: ServiceAccount,
  fetchFn: typeof fetch = fetch,
  nowSeconds: number = Math.floor(Date.now() / 1000),
): Promise<string> {
  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64Url(JSON.stringify({
    iss: sa.client_email,
    scope: FCM_SCOPE,
    aud: TOKEN_URL,
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  }));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  const assertion = `${header}.${claims}.${base64Url(signature)}`;

  const res = await fetchFn(TOKEN_URL, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!res.ok) throw new Error(`FCM OAuth failed: ${res.status}`);
  const json = await res.json();
  return json.access_token as string;
}

/** Sends every job (FCM v1 has no batch endpoint: one request each, BATCH_SIZE at a time). */
export async function sendAll(
  jobs: PushJob[],
  sa: ServiceAccount,
  accessToken: string,
  fetchFn: typeof fetch = fetch,
): Promise<SendResult> {
  const result: SendResult = { sent: 0, failed: [], invalidTokens: [] };
  const url = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

  for (let i = 0; i < jobs.length; i += BATCH_SIZE) {
    const batch = jobs.slice(i, i + BATCH_SIZE);
    await Promise.all(batch.map(async (job) => {
      try {
        const res = await fetchFn(url, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${accessToken}`,
          },
          body: JSON.stringify(buildMessage(job)),
        });
        if (res.ok) {
          result.sent++;
          return;
        }
        let errorStatus: string | undefined;
        let details: FcmErrorDetail[] = [];
        try {
          const body = await res.json();
          errorStatus = body?.error?.status;
          // FCM puts the precise code (e.g. UNREGISTERED) in error.details[].errorCode.
          details = body?.error?.details ?? [];
          const detail = details.find((d) => d.errorCode);
          if (detail?.errorCode) errorStatus = detail.errorCode;
        } catch (_) { /* non-JSON error body */ }
        result.failed.push({ token: job.token, status: errorStatus ?? String(res.status) });
        if (isInvalidTokenError(errorStatus, details)) result.invalidTokens.push(job.token);
      } catch (_) {
        result.failed.push({ token: job.token, status: "NETWORK_ERROR" });
      }
    }));
  }
  return result;
}
