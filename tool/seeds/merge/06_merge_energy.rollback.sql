-- Rollback for 06_merge_energy.sql (#267). Removes the spawn handler, the shared
-- grant function and the config, and puts back the placeholder constants and the
-- learning handler 02 and 05 relied on before #267 (cap 100, regeneration 300
-- seconds, the same learning amounts and daily caps). Energy already spent or
-- granted and the ledger rows are kept. Before running it, restore the 02
-- dispatcher and merge_emit_event without the spawn_requested branch (re-apply
-- 02 from the commit before #267), or spawn_requested will fail at runtime.

BEGIN;

DROP FUNCTION IF EXISTS public.merge_handle_spawn_requested(uuid, uuid, jsonb);

-- The learning handler as 05 shipped it, with its own limits.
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

-- The placeholder constants 02 used before #267.
CREATE OR REPLACE FUNCTION public.merge_energy_cap()
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$ SELECT 100 $$;

CREATE OR REPLACE FUNCTION public.merge_energy_regen_seconds()
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$ SELECT 300 $$;

DROP FUNCTION IF EXISTS public.merge_grant_energy(uuid, uuid, text, text);
DROP FUNCTION IF EXISTS public.merge_energy_rule(text);
DROP FUNCTION IF EXISTS public.merge_energy_spawn_cost();
DROP FUNCTION IF EXISTS public.merge_energy_config();

REVOKE ALL ON FUNCTION public.merge_energy_cap() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_energy_regen_seconds() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_learning_energy_config() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_handle_learning_event(uuid, uuid, text, jsonb)
  FROM PUBLIC, anon, authenticated;

COMMIT;
