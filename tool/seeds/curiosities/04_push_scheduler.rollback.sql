-- Rollback for 04_push_scheduler.sql (#240). Leaves pg_cron/pg_net and the Vault secrets in place.

BEGIN;

DO $cron$
BEGIN
  PERFORM cron.unschedule('curiosity-push-scheduler')
  WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'curiosity-push-scheduler');
END
$cron$;

DROP FUNCTION IF EXISTS public.delete_push_tokens(text[]);
DROP FUNCTION IF EXISTS public.claim_due_curiosity_pushes();
DROP FUNCTION IF EXISTS public.assign_due_daily_curiosity_assignments();
DROP TABLE IF EXISTS public.push_scheduler_config;

COMMIT;
