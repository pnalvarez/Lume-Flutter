-- #269 Lume Merge: museum evolution.
-- Epic #247. Idempotent. One transaction. Rollback: 04_merge_museum.rollback.sql.
-- Depends on 01_merge_catalog.sql (#250), 02_merge_player_state.sql (#251) and
-- 03_merge_orders.sql (#268). Apply right after 03: the 02 dispatcher calls the handler below. DO NOT apply
-- without owner go-ahead. Dry-run with BEGIN + RAISE EXCEPTION. Tests:
-- tests/04_merge_museum_test.sql (rolls back).
--
-- stage_unlock_requested: payload {"stage": 2..5}. It must be the stage right
-- after the player's current one. The handler spends that stage's coin_cost
-- (merge_museum_stages), moves the player to the stage and returns it. Costs
-- and unlock keys live in the catalog, not here. Rejected with 22023 when the
-- stage is already unlocked, is not the next one, or the coins are not enough.
-- A replay with the same event id returns the first result without spending
-- again.
--
-- What a stage unlocks (second generator, wings, hall) comes from the catalog
-- column unlocks and is returned by merge_get_state as "unlocks": every key of
-- every stage up to the player's, in stage order. Orders for the new stage are
-- issued by the next merge_get_state read (03_merge_orders.sql); the player
-- row update wakes the realtime watcher, so the app re-reads right away.
--
-- Trust: coins come from delivered orders (#268), which a modified client can
-- claim. Spending is checked on the server, so a stage can only be bought with
-- coins the player holds, and each stage can be bought once.

BEGIN;

CREATE OR REPLACE FUNCTION public.merge_handle_stage_unlock_requested(
  p_user_id uuid,
  p_event_id uuid,
  p_payload jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_target smallint;
  v_current smallint;
  v_coins integer;
  v_cost integer;
  v_name text;
  v_unlocks jsonb;
BEGIN
  IF jsonb_typeof(p_payload -> 'stage') IS DISTINCT FROM 'number' THEN
    RAISE EXCEPTION 'invalid stage_unlock_requested payload: stage must be a number'
      USING ERRCODE = '22023';
  END IF;
  -- Separate check: SQL does not guarantee the order of OR terms, and the cast
  -- below is only safe once the value is known to be a number.
  IF (p_payload ->> 'stage')::numeric <> trunc((p_payload ->> 'stage')::numeric)
     OR (p_payload ->> 'stage')::numeric NOT BETWEEN 1 AND 5 THEN
    RAISE EXCEPTION 'invalid stage_unlock_requested payload: stage must be an integer from 1 to 5'
      USING ERRCODE = '22023';
  END IF;
  v_target := (p_payload ->> 'stage')::numeric::smallint;

  -- Serialize with merge_get_state and the other handlers for this player.
  SELECT p.museum_stage, p.coins INTO v_current, v_coins
  FROM public.merge_players p WHERE p.user_id = p_user_id FOR UPDATE;

  IF v_target <= v_current THEN
    RAISE EXCEPTION 'museum stage % is already unlocked', v_target USING ERRCODE = '22023';
  END IF;
  IF v_target <> v_current + 1 THEN
    RAISE EXCEPTION 'museum stage % is not the next stage', v_target USING ERRCODE = '22023';
  END IF;

  SELECT s.coin_cost, s.name, s.unlocks INTO v_cost, v_name, v_unlocks
  FROM public.merge_museum_stages s WHERE s.stage = v_target;
  IF v_cost IS NULL THEN
    RAISE EXCEPTION 'museum stage % is not in the catalog', v_target USING ERRCODE = '22023';
  END IF;
  IF v_coins < v_cost THEN
    RAISE EXCEPTION 'not enough coins for museum stage %: % needed, % available',
      v_target, v_cost, v_coins USING ERRCODE = '22023';
  END IF;

  UPDATE public.merge_players
  SET coins = coins - v_cost, museum_stage = v_target, updated_at = now()
  WHERE user_id = p_user_id
  RETURNING coins INTO v_coins;

  RETURN jsonb_build_object(
    'unlocked', true,
    'stage', v_target,
    'name', v_name,
    'coins_spent', v_cost,
    'coins', v_coins,
    'unlocks', v_unlocks
  );
END
$$;

-- Every unlock key of the stages up to p_stage, in stage order.
CREATE OR REPLACE FUNCTION public.merge_unlocked_keys(p_stage smallint)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = public, pg_temp
AS $$
  SELECT COALESCE(jsonb_agg(u.key ORDER BY s.stage, u.ord), '[]'::jsonb)
  FROM public.merge_museum_stages s
  CROSS JOIN LATERAL jsonb_array_elements_text(s.unlocks) WITH ORDINALITY AS u(key, ord)
  WHERE s.stage <= p_stage;
$$;

REVOKE ALL ON FUNCTION public.merge_handle_stage_unlock_requested(uuid, uuid, jsonb)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_unlocked_keys(smallint) FROM PUBLIC, anon, authenticated;

COMMIT;

-- Verify:
-- Not callable by the app (expect false for each):
-- SELECT has_function_privilege('authenticated', 'public.merge_handle_stage_unlock_requested(uuid,uuid,jsonb)', 'EXECUTE'),
--        has_function_privilege('authenticated', 'public.merge_unlocked_keys(smallint)', 'EXECUTE');
-- As a signed-in user with enough coins:
-- merge_emit_event('stage_unlock_requested', '{"stage": 2}', '<uuid>'), then merge_get_state()
-- shows museum_stage 2 and unlocks ["generator:easel", "generator:globe"].
-- Run the Supabase advisors afterwards (security and performance).
