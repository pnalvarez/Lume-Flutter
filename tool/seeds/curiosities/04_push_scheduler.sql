-- #240 Curiosity of the Day: push scheduler (config, assignment, push claiming, cron).
-- Depends on 02_daily_curiosity.sql (#235) and 03_push_devices.sql (#239). Idempotent.
-- Rollback: 04_push_scheduler.rollback.sql.
--
-- Flow, every 15 minutes: pg_cron -> pg_net -> Edge Function `curiosity-push`, which (service role):
--   1. rpc assign_due_daily_curiosity_assignments()  -> today's row for every enabled device's local day
--   2. rpc claim_due_curiosity_pushes()    -> atomically claims due pushes (bumps pushes_sent)
--   3. sends them through FCM, then rpc delete_push_tokens(<invalid tokens>)
--
-- Claiming BEFORE sending is what makes a run idempotent: two overlapping runs can never claim
-- the same attempt (at-most-once; a failed FCM call loses that attempt rather than double-sending).

BEGIN;

-- Server-side settings so times and attempts change without an app release.
-- Single row (id is forced to true). Edit with plain UPDATE, e.g.
--   UPDATE push_scheduler_config SET attempt_hours = '{11,16,19}';
CREATE TABLE IF NOT EXISTS public.push_scheduler_config (
  id                  boolean PRIMARY KEY DEFAULT true CHECK (id),
  enabled             boolean NOT NULL DEFAULT true,
  attempt_hours       numeric[] NOT NULL DEFAULT '{10,15,20}', -- local hour of attempt 1, 2, 3 (10.5 = 10:30)
  max_attempts        smallint NOT NULL DEFAULT 3 CHECK (max_attempts BETWEEN 0 AND 3),
  window_start_hour   numeric NOT NULL DEFAULT 9,               -- never push before (local)
  window_end_hour     numeric NOT NULL DEFAULT 21,              -- never push at/after (local)
  CHECK (window_start_hour < window_end_hour)
);

INSERT INTO public.push_scheduler_config (id) VALUES (true) ON CONFLICT (id) DO NOTHING;

-- Service role only: RLS on with no policies, no grants for clients.
ALTER TABLE public.push_scheduler_config ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.push_scheduler_config FROM PUBLIC, anon, authenticated;

-- Step 1. Insert today's row (local day of each enabled device) for users that have none yet,
-- using the same selection as the app-open fallback (assign_daily_curiosity). Running it for
-- any missing row, not only in the first minutes of the day, also recovers from a missed run.
CREATE OR REPLACE FUNCTION public.assign_due_daily_curiosity_assignments()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_enabled boolean;
  v_count integer := 0;
  r record;
BEGIN
  SELECT enabled INTO v_enabled FROM push_scheduler_config WHERE id;
  IF NOT COALESCE(v_enabled, false) THEN
    RETURN 0;
  END IF;

  FOR r IN
    SELECT DISTINCT pd.user_id, (now() AT TIME ZONE pd.timezone)::date AS local_day
    FROM push_devices pd
    WHERE pd.notifications_enabled
      AND NOT EXISTS (
        SELECT 1 FROM daily_curiosity_assignments d
        WHERE d.user_id = pd.user_id
          AND d.day = (now() AT TIME ZONE pd.timezone)::date
      )
  LOOP
    -- Returns NULL (no row) while no active curiosity exists; it never raises for that.
    IF assign_daily_curiosity(r.user_id, r.local_day) IS NOT NULL THEN
      v_count := v_count + 1;
    END IF;
  END LOOP;

  RETURN v_count;
END;
$function$;

-- Step 2. Claim the pushes due right now and return one row per device to notify.
-- Per user/day: slot = how many configured attempt times have passed (capped by max_attempts);
-- a push is due when pushes_sent < slot, the day's curiosity is still unopened and the device's
-- local time is inside [window_start, window_end). One push per run: pushes_sent jumps to slot,
-- so attempts missed by a late run are skipped instead of bunched together.
CREATE OR REPLACE FUNCTION public.claim_due_curiosity_pushes()
 RETURNS TABLE (
   token text,
   user_id uuid,
   day date,
   curiosity_id uuid,
   title text,
   teaser text,
   attempt smallint
 )
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  cfg push_scheduler_config%ROWTYPE;
BEGIN
  SELECT * INTO cfg FROM push_scheduler_config WHERE id;
  IF NOT FOUND OR NOT cfg.enabled THEN
    RETURN;
  END IF;

  RETURN QUERY
  WITH device_slots AS (
    SELECT
      pd.token AS d_token,
      pd.user_id AS d_user_id,
      lt.ts::date AS local_day,
      least(
        cfg.max_attempts,
        (SELECT count(*) FROM unnest(cfg.attempt_hours) h WHERE h <= lt.hr)
      )::smallint AS slot
    FROM push_devices pd
    CROSS JOIN LATERAL (
      SELECT l.ts,
             extract(hour FROM l.ts) + extract(minute FROM l.ts) / 60.0 AS hr
      FROM (SELECT now() AT TIME ZONE pd.timezone AS ts) l
    ) lt
    WHERE pd.notifications_enabled
      AND lt.hr >= cfg.window_start_hour
      AND lt.hr < cfg.window_end_hour
  ),
  due AS (
    SELECT ds.d_user_id, ds.local_day, max(ds.slot) AS slot
    FROM device_slots ds
    JOIN daily_curiosity_assignments dc
      ON dc.user_id = ds.d_user_id AND dc.day = ds.local_day
    WHERE dc.opened_at IS NULL AND dc.pushes_sent < ds.slot
    GROUP BY ds.d_user_id, ds.local_day
  ),
  claimed AS (
    -- The WHERE is re-evaluated under the row lock, so a concurrent run cannot claim it twice.
    UPDATE daily_curiosity_assignments dc
    SET pushes_sent = due.slot, last_push_at = now()
    FROM due
    WHERE dc.user_id = due.d_user_id
      AND dc.day = due.local_day
      AND dc.opened_at IS NULL
      AND dc.pushes_sent < due.slot
    RETURNING dc.user_id AS c_user_id, dc.day AS c_day, dc.curiosity_id AS c_curiosity_id,
              dc.pushes_sent AS c_attempt
  )
  SELECT ds.d_token, cl.c_user_id, cl.c_day, cl.c_curiosity_id, c.title, c.teaser, cl.c_attempt
  FROM claimed cl
  JOIN device_slots ds ON ds.d_user_id = cl.c_user_id AND ds.local_day = cl.c_day
  JOIN curiosities c ON c.id = cl.c_curiosity_id;
END;
$function$;

-- Step 3. Drop tokens FCM reported as invalid/unregistered.
CREATE OR REPLACE FUNCTION public.delete_push_tokens(p_tokens text[])
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_count integer;
BEGIN
  DELETE FROM push_devices WHERE token = ANY (p_tokens);
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$function$;

REVOKE ALL ON FUNCTION public.assign_due_daily_curiosity_assignments() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.claim_due_curiosity_pushes() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.delete_push_tokens(text[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.assign_due_daily_curiosity_assignments() TO service_role;
GRANT EXECUTE ON FUNCTION public.claim_due_curiosity_pushes() TO service_role;
GRANT EXECUTE ON FUNCTION public.delete_push_tokens(text[]) TO service_role;

-- Cron. Needs the pg_cron and pg_net extensions and two Vault secrets (create once, see the
-- setup notes below): `project_url` and `curiosity_push_cron_secret` (same value as the Edge
-- Function secret CRON_SECRET). Re-running replaces the job.
CREATE EXTENSION IF NOT EXISTS pg_cron;
CREATE EXTENSION IF NOT EXISTS pg_net;

DO $cron$
BEGIN
  PERFORM cron.unschedule('curiosity-push-scheduler')
  WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'curiosity-push-scheduler');
END
$cron$;

SELECT cron.schedule(
  'curiosity-push-scheduler',
  '*/15 * * * *',
  $job$
  SELECT net.http_post(
    url := (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'project_url')
           || '/functions/v1/curiosity-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret',
      (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'curiosity_push_cron_secret')
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 30000
  );
  $job$
);

COMMIT;

-- One-time setup (SQL editor / CLI, never committed):
--   SELECT vault.create_secret('https://<ref>.supabase.co', 'project_url');
--   SELECT vault.create_secret('<random string>', 'curiosity_push_cron_secret');
--   supabase secrets set CRON_SECRET=<same random string> FCM_SERVICE_ACCOUNT='<service account JSON>'
--   supabase functions deploy curiosity-push --no-verify-jwt
--
-- Verify on a Supabase branch (service role):
--   SELECT assign_due_daily_curiosity_assignments();      -- N; rerun -> 0 (idempotent)
--   SELECT * FROM claim_due_curiosity_pushes(); -- rows only inside 09:00-21:00 local and past an attempt hour
--   SELECT * FROM claim_due_curiosity_pushes(); -- empty: same window never double-claims
--   SELECT pushes_sent, last_push_at FROM daily_curiosity_assignments;
--   UPDATE daily_curiosity_assignments SET opened_at = now(); SELECT * FROM claim_due_curiosity_pushes(); -- empty
--   SELECT * FROM cron.job_run_details ORDER BY start_time DESC LIMIT 5;
