// Curiosity of the Day push scheduler (#240). Invoked every 15 minutes by pg_cron via pg_net
// (see tool/seeds/curiosities/04_push_scheduler.sql). Deployed with --no-verify-jwt; the caller
// is authenticated with the shared `x-cron-secret` header instead.
//
// Secrets: CRON_SECRET, FCM_SERVICE_ACCOUNT (service account JSON). SUPABASE_URL and
// SUPABASE_SERVICE_ROLE_KEY are injected by the platform.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { getAccessToken, type PushJob, sendAll, type ServiceAccount } from "./fcm.ts";

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req) => {
  const cronSecret = Deno.env.get("CRON_SECRET");
  const provided = req.headers.get("x-cron-secret") ?? "";
  if (!cronSecret || !constantTimeEqual(provided, cronSecret)) {
    return json({ error: "unauthorized" }, 401);
  }

  const saRaw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!saRaw) return json({ error: "FCM_SERVICE_ACCOUNT not configured" }, 500);

  // Validate credentials and fetch the OAuth token BEFORE claiming anything: claiming bumps
  // pushes_sent, so a bad service account or failed Google call after that would burn the attempt
  // without sending. One token call every 15 minutes is cheap.
  let sa: ServiceAccount;
  try {
    sa = JSON.parse(saRaw) as ServiceAccount;
  } catch {
    return json({ error: "FCM_SERVICE_ACCOUNT is not valid JSON" }, 500);
  }
  let accessToken: string;
  try {
    accessToken = await getAccessToken(sa);
  } catch (e) {
    return json({ error: (e as Error).message, step: "auth" }, 500);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } },
  );

  // Step 1: make sure every enabled user has today's row, even if the app was never opened.
  const assigned = await supabase.rpc("assign_due_daily_curiosities");
  if (assigned.error) return json({ error: assigned.error.message, step: "assign" }, 500);

  // Step 2: atomically claim the pushes due now (bumps pushes_sent before anything is sent, so a
  // repeated or overlapping run in the same window finds nothing left to claim).
  const claimed = await supabase.rpc("claim_due_curiosity_pushes");
  if (claimed.error) return json({ error: claimed.error.message, step: "claim" }, 500);

  const jobs: PushJob[] = (claimed.data ?? []).map((
    r: { token: string; title: string; teaser: string; day: string; attempt: number },
  ) => ({ token: r.token, title: r.title, teaser: r.teaser, day: r.day, attempt: r.attempt }));

  if (jobs.length === 0) {
    return json({ assigned: assigned.data, claimed: 0, sent: 0, failedTokens: [], deleted: 0 });
  }

  const result = await sendAll(jobs, sa, accessToken);

  // Step 3: remove tokens FCM says are dead.
  let deleted = 0;
  if (result.invalidTokens.length > 0) {
    const del = await supabase.rpc("delete_push_tokens", { p_tokens: result.invalidTokens });
    if (del.error) console.error("delete_push_tokens failed", del.error.message);
    else deleted = del.data as number;
  }

  return json({
    assigned: assigned.data,
    claimed: jobs.length,
    sent: result.sent,
    failedTokens: result.failed,
    deleted,
  });
});
