-- #270 Lume Merge: learning-to-energy events.
-- Epic #247. Idempotent. One transaction. Rollback: 05_merge_learning_energy.rollback.sql.
-- Depends on 01_merge_catalog.sql (#250), 02_merge_player_state.sql (#251) and
-- 03_merge_orders.sql (#268, merge_get_state calls it). Apply right after 04: the
-- 02 dispatcher calls the handler below. DO NOT apply without owner go-ahead. Dry-run with BEGIN + RAISE EXCEPTION. Tests:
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
-- Grants: amount per event and a daily cap per source, from
-- merge_learning_energy_config(). Values are placeholders (starting
-- hypotheses, not validated balance); #267 owns the shared energy config and
-- may replace this function. The cap is per source and per day in
-- America/Sao_Paulo (the backend's day). An event that finds the cap reached
-- is recorded with granted = 0 and does not grant later. Earned energy may go
-- above the cap, and the server-clock regeneration is applied first.
--
-- Accounts without a merge_players row are ignored: nothing is recorded and
-- nothing is created, so players who never open Merge are unaffected. A
-- failure inside a trigger is logged as a WARNING and never blocks the
-- learning action.

BEGIN;

-- Tuning: energy per event and daily cap per source.
CREATE OR REPLACE FUNCTION public.merge_learning_energy_config()
RETURNS TABLE (source text, amount integer, daily_cap integer)
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$
  SELECT * FROM (VALUES
    ('card_read'::text,                 2,  10),
    ('submodule_completed'::text,      10,  50),
    ('minigame_completed'::text,        5,  25),
    ('daily_challenge_completed'::text, 15, 15),
    ('review_completed'::text,         10,  30)
  ) AS v (source, amount, daily_cap)
$$;

-- Handler for the five learning event types. payload: {"source": text,
-- "reference": text}, informational. Grants min(amount, room left today).
CREATE OR REPLACE FUNCTION public.merge_handle_learning_event(
  p_user_id uuid,
  p_event_id uuid,
  p_type text,
  p_payload jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_amount integer;
  v_cap integer;
  v_today date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
  v_granted_today integer;
  v_grant integer;
  v_player public.merge_players%ROWTYPE;
  v_energy integer;
  v_energy_at timestamptz;
BEGIN
  SELECT c.amount, c.daily_cap INTO v_amount, v_cap
  FROM public.merge_learning_energy_config() c WHERE c.source = p_type;
  IF v_amount IS NULL THEN
    RAISE EXCEPTION 'unknown learning event type: %', p_type USING ERRCODE = '22023';
  END IF;

  -- Serialize with merge_get_state and the other handlers for this player.
  SELECT * INTO v_player FROM public.merge_players WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('granted', 0, 'reason', 'no_player');
  END IF;

  SELECT COALESCE(sum(l.delta), 0) INTO v_granted_today
  FROM public.merge_energy_ledger l
  WHERE l.user_id = p_user_id
    AND l.reason = 'learning:' || p_type
    AND (l.created_at AT TIME ZONE 'America/Sao_Paulo')::date = v_today;

  v_grant := LEAST(v_amount, GREATEST(0, v_cap - v_granted_today));
  IF v_grant = 0 THEN
    RETURN jsonb_build_object('granted', 0, 'reason', 'daily_cap', 'energy', v_player.energy);
  END IF;

  SELECT r.energy, r.energy_updated_at INTO v_energy, v_energy_at
  FROM public.merge_recompute_energy(v_player.energy, v_player.energy_updated_at, now()) r;
  v_energy := v_energy + v_grant;

  UPDATE public.merge_players
  SET energy = v_energy, energy_updated_at = v_energy_at, updated_at = now()
  WHERE user_id = p_user_id;

  INSERT INTO public.merge_energy_ledger (user_id, event_id, delta, reason, balance_after)
  VALUES (p_user_id, p_event_id, v_grant, 'learning:' || p_type, v_energy);

  RETURN jsonb_build_object('granted', v_grant, 'energy', v_energy);
END
$$;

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

REVOKE ALL ON FUNCTION public.merge_learning_energy_config() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_handle_learning_event(uuid, uuid, text, jsonb)
  FROM PUBLIC, anon, authenticated;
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
-- Not callable by the app (expect false for each):
-- SELECT has_function_privilege('authenticated', 'public.merge_emit_learning_event(uuid,text,text,text)', 'EXECUTE'),
--        has_function_privilege('authenticated', 'public.merge_handle_learning_event(uuid,uuid,text,jsonb)', 'EXECUTE');
-- Learning events cannot be emitted by the app (expect an error 42501):
-- SELECT merge_emit_event('card_read', '{}', gen_random_uuid());
-- Run the Supabase advisors afterwards (security and performance).
