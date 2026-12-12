-- #270 Lume Merge: learning-to-energy events.
-- Epic #247. Idempotent. One transaction. Rollback: 05_merge_learning_energy.rollback.sql.
-- Depends on 01_merge_catalog.sql (#250), 02_merge_player_state.sql (#251) and
-- 03_merge_orders.sql (#268, merge_get_state calls it). Apply 06_merge_energy.sql (#267)
-- right after this file: the 02 dispatcher calls the learning handler defined there.
-- DO NOT apply without owner go-ahead. Dry-run with BEGIN + RAISE EXCEPTION. Tests:
-- tests/05_merge_learning_energy_test.sql (rolls back).
--
-- Learning grants are backend events, so trails and minigames need no Merge
-- code. Triggers on the tables below call merge_emit_learning_event, which
-- hands a trigger-origin event to merge_dispatch_event. The idempotency key is
-- 'trigger:<source>:<reference>', so a replayed trigger never grants twice.
--
-- Where each source is recorded (confirmed on Lume-Server, public schema):
--   card_read                  user_curiosities   seen becomes true; reference = curiosity id.
--   submodule_completed        xp_events          event_type 'submodule_cleared' (first clear
--                                                 only; replays use 'submodule_replay');
--                                                 reference = source_id ('sub-<id>').
--   minigame_completed         game_matches       finished_at set; reference = 'match-<id>'.
--                              xp_events          event_type 'arcade_round';
--                                                 reference = 'arcade-<xp_events.id>'.
--   daily_challenge_completed  user_daily_game_challenge   completed_at set;
--                                                 reference = daily_game_challenge_id.
--   review_completed           (none yet)         No table records a finished review today
--                                                 (question_attempts is empty and has no
--                                                 session completion). The handler exists;
--                                                 the trigger comes with the review feature.
--
-- Grants: amount per event and the daily cap per source come from the shared
-- energy config in 06_merge_energy.sql (#267), which also holds the handler
-- merge_handle_learning_event and the rules for the daily cap (per source and
-- per day in America/Sao_Paulo, the backend's day). Apply 06 right after this
-- file: the dispatcher calls that handler.
--
-- Accounts without a merge_players row are ignored: nothing is recorded and
-- nothing is created, so players who never open Merge are unaffected. A
-- failure inside a trigger is logged as a WARNING and never blocks the
-- learning action.

BEGIN;

-- Used by the triggers. Ignores accounts without Merge state and never raises.
CREATE OR REPLACE FUNCTION public.merge_emit_learning_event(
  p_user_id uuid,
  p_type text,
  p_source text,
  p_reference text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF p_user_id IS NULL OR p_reference IS NULL THEN
    RETURN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.merge_players p WHERE p.user_id = p_user_id) THEN
    RETURN;
  END IF;
  PERFORM public.merge_dispatch_event(
    p_user_id,
    p_type,
    jsonb_build_object('source', p_source, 'reference', p_reference),
    'trigger:' || p_source || ':' || p_reference,
    'trigger'
  );
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'merge learning event % failed for %: %', p_type, p_reference, SQLERRM;
END
$$;

-- Trigger functions. Each one only decides whether the row is a completion.
CREATE OR REPLACE FUNCTION public.trg_merge_card_read()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.seen IS TRUE AND (TG_OP = 'INSERT' OR OLD.seen IS DISTINCT FROM TRUE) THEN
    PERFORM public.merge_emit_learning_event(
      NEW.user_id, 'card_read', 'card', NEW.curiosity_id::text);
  END IF;
  RETURN NEW;
END
$$;

CREATE OR REPLACE FUNCTION public.trg_merge_match_finished()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF OLD.finished_at IS NULL AND NEW.finished_at IS NOT NULL THEN
    PERFORM public.merge_emit_learning_event(
      NEW.user_id, 'minigame_completed', 'minigame', 'match-' || NEW.id::text);
  END IF;
  RETURN NEW;
END
$$;

CREATE OR REPLACE FUNCTION public.trg_merge_xp_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.event_type = 'submodule_cleared' THEN
    PERFORM public.merge_emit_learning_event(
      NEW.user_id, 'submodule_completed', 'submodule',
      COALESCE(NEW.source_id, NEW.id::text));
  ELSIF NEW.event_type = 'arcade_round' THEN
    PERFORM public.merge_emit_learning_event(
      NEW.user_id, 'minigame_completed', 'minigame', 'arcade-' || NEW.id::text);
  END IF;
  RETURN NEW;
END
$$;

CREATE OR REPLACE FUNCTION public.trg_merge_daily_challenge()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.completed_at IS NOT NULL
     AND (TG_OP = 'INSERT' OR OLD.completed_at IS NULL) THEN
    PERFORM public.merge_emit_learning_event(
      NEW.user_id, 'daily_challenge_completed', 'daily_challenge',
      NEW.daily_game_challenge_id::text);
  END IF;
  RETURN NEW;
END
$$;

DROP TRIGGER IF EXISTS merge_card_read ON public.user_curiosities;
CREATE TRIGGER merge_card_read
  AFTER INSERT OR UPDATE OF seen ON public.user_curiosities
  FOR EACH ROW EXECUTE FUNCTION public.trg_merge_card_read();

DROP TRIGGER IF EXISTS merge_match_finished ON public.game_matches;
CREATE TRIGGER merge_match_finished
  AFTER UPDATE OF finished_at ON public.game_matches
  FOR EACH ROW EXECUTE FUNCTION public.trg_merge_match_finished();

DROP TRIGGER IF EXISTS merge_xp_event ON public.xp_events;
CREATE TRIGGER merge_xp_event
  AFTER INSERT ON public.xp_events
  FOR EACH ROW
  WHEN (NEW.event_type IN ('submodule_cleared', 'arcade_round'))
  EXECUTE FUNCTION public.trg_merge_xp_event();

DROP TRIGGER IF EXISTS merge_daily_challenge ON public.user_daily_game_challenge;
CREATE TRIGGER merge_daily_challenge
  AFTER INSERT OR UPDATE OF completed_at ON public.user_daily_game_challenge
  FOR EACH ROW EXECUTE FUNCTION public.trg_merge_daily_challenge();

REVOKE ALL ON FUNCTION public.merge_emit_learning_event(uuid, text, text, text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_merge_card_read() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_merge_match_finished() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_merge_xp_event() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.trg_merge_daily_challenge() FROM PUBLIC, anon, authenticated;

COMMIT;

-- Verify:
-- Four triggers exist (expect 4 rows):
-- SELECT tgname FROM pg_trigger WHERE tgname IN
--   ('merge_card_read', 'merge_match_finished', 'merge_xp_event', 'merge_daily_challenge');
-- Not callable by the app (expect false):
-- SELECT has_function_privilege('authenticated', 'public.merge_emit_learning_event(uuid,text,text,text)', 'EXECUTE');
-- Learning events cannot be emitted by the app (expect an error 42501):
-- SELECT merge_emit_event('card_read', '{}', gen_random_uuid());
-- Run the Supabase advisors afterwards (security and performance).
