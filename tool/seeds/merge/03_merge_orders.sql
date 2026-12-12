-- #268 Lume Merge: orders and coins.
-- Epic #247. Idempotent. One transaction. Rollback: 03_merge_orders.rollback.sql.
-- Depends on 01_merge_catalog.sql (#250) and 02_merge_player_state.sql (#251).
-- Apply right after 02: its dispatcher and merge_get_state call the functions
-- below. DO NOT apply without owner go-ahead. Dry-run with BEGIN + RAISE
-- EXCEPTION. Tests: tests/03_merge_orders_test.sql (rolls back).
--
-- Order issuing: a player has up to merge_max_open_orders() active orders,
-- drawn from merge_orders whose min_museum_stage is at most the player's stage.
-- Lowest stage first, then slug, and an order is never issued twice to the same
-- player. merge_get_state tops the player up on every read, so the first
-- orders appear on first use and a stage unlock (#269) opens the next ones.
-- When the catalog has no eligible order left the player simply has fewer.
--
-- order_delivered: payload {"order_id": uuid, "items": [{"chain", "level"}]}.
-- The delivered items must be exactly the order's required items (same
-- multiset, any order). A valid delivery credits coin_reward once, marks the
-- order delivered and issues the next order. Replaying the same event id
-- returns the first result; delivering an order that is not active is
-- rejected.
--
-- Trust: like board_saved, the items come from the client and are not checked
-- against the board. A modified client can deliver any active order without
-- having the items. Coins are therefore bounded rather than protected: each
-- order pays once and there are 20 of them. #269 and later tickets should not
-- treat coins as proof of play.

BEGIN;

-- Tuning constant.
CREATE OR REPLACE FUNCTION public.merge_max_open_orders()
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$ SELECT 3 $$;

-- Fills the player's active orders up to merge_max_open_orders() and returns
-- the ids of the orders issued now. The caller holds the player row lock
-- (merge_get_state and the handlers do), which serializes issuing per player.
CREATE OR REPLACE FUNCTION public.merge_issue_orders(p_user_id uuid)
RETURNS uuid[]
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_stage smallint;
  v_active integer;
  v_issued uuid[];
BEGIN
  SELECT p.museum_stage INTO v_stage
  FROM public.merge_players p WHERE p.user_id = p_user_id;
  IF v_stage IS NULL THEN
    RETURN ARRAY[]::uuid[];
  END IF;

  SELECT count(*) INTO v_active
  FROM public.merge_player_orders po
  WHERE po.user_id = p_user_id AND po.status = 'active';

  IF v_active >= public.merge_max_open_orders() THEN
    RETURN ARRAY[]::uuid[];
  END IF;

  WITH picked AS (
    SELECT o.id
    FROM public.merge_orders o
    WHERE o.min_museum_stage <= v_stage
      AND NOT EXISTS (
        SELECT 1 FROM public.merge_player_orders po
        WHERE po.user_id = p_user_id AND po.order_id = o.id
      )
    ORDER BY o.min_museum_stage, o.slug
    LIMIT public.merge_max_open_orders() - v_active
  ),
  inserted AS (
    INSERT INTO public.merge_player_orders (user_id, order_id)
    SELECT p_user_id, picked.id FROM picked
    ON CONFLICT (user_id, order_id) DO NOTHING
    RETURNING order_id
  )
  SELECT COALESCE(array_agg(order_id), ARRAY[]::uuid[]) INTO v_issued FROM inserted;

  RETURN v_issued;
END
$$;

-- order_delivered handler.
CREATE OR REPLACE FUNCTION public.merge_handle_order_delivered(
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
  v_order_id uuid;
  v_items jsonb := p_payload -> 'items';
  v_required jsonb;
  v_reward integer;
  v_player_order uuid;
  v_delivered text[];
  v_expected text[];
  v_coins integer;
  v_next uuid[];
BEGIN
  IF jsonb_typeof(p_payload -> 'order_id') IS DISTINCT FROM 'string' THEN
    RAISE EXCEPTION 'invalid order_delivered payload: order_id is required' USING ERRCODE = '22023';
  END IF;
  BEGIN
    v_order_id := (p_payload ->> 'order_id')::uuid;
  EXCEPTION WHEN invalid_text_representation THEN
    RAISE EXCEPTION 'invalid order_delivered payload: order_id is not a uuid' USING ERRCODE = '22023';
  END;

  IF jsonb_typeof(v_items) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'invalid order_delivered payload: items must be an array' USING ERRCODE = '22023';
  END IF;
  -- Separate check: SQL does not guarantee the order of OR terms, and the
  -- length is only defined for an array.
  IF jsonb_array_length(v_items) NOT BETWEEN 1 AND 10 THEN
    RAISE EXCEPTION 'invalid order_delivered payload: items must hold 1 to 10 entries' USING ERRCODE = '22023';
  END IF;
  IF EXISTS (
    SELECT 1 FROM jsonb_array_elements(v_items) AS i(item)
    WHERE jsonb_typeof(i.item) <> 'object'
       OR jsonb_typeof(i.item -> 'chain') IS DISTINCT FROM 'string'
       OR jsonb_typeof(i.item -> 'level') IS DISTINCT FROM 'number'
  ) THEN
    RAISE EXCEPTION 'invalid order_delivered payload: each item needs a chain and a level' USING ERRCODE = '22023';
  END IF;

  -- Serialize with merge_get_state and the other handlers for this player.
  PERFORM 1 FROM public.merge_players p WHERE p.user_id = p_user_id FOR UPDATE;

  SELECT po.id, o.required_items, o.coin_reward
  INTO v_player_order, v_required, v_reward
  FROM public.merge_player_orders po
  JOIN public.merge_orders o ON o.id = po.order_id
  WHERE po.user_id = p_user_id AND po.order_id = v_order_id AND po.status = 'active';

  IF v_player_order IS NULL THEN
    RAISE EXCEPTION 'order is not active for this player' USING ERRCODE = '22023';
  END IF;

  SELECT array_agg((r.item ->> 'chain') || ':' || trim_scale((r.item ->> 'level')::numeric)::text
                   ORDER BY (r.item ->> 'chain'), (r.item ->> 'level')::numeric)
  INTO v_delivered
  FROM jsonb_array_elements(v_items) AS r(item);

  SELECT array_agg((r.item ->> 'chain') || ':' || trim_scale((r.item ->> 'level')::numeric)::text
                   ORDER BY (r.item ->> 'chain'), (r.item ->> 'level')::numeric)
  INTO v_expected
  FROM jsonb_array_elements(v_required) AS r(item);

  IF v_delivered IS DISTINCT FROM v_expected THEN
    RAISE EXCEPTION 'delivered items do not match the order' USING ERRCODE = '22023';
  END IF;

  UPDATE public.merge_player_orders
  SET status = 'delivered', delivered_at = now()
  WHERE id = v_player_order;

  UPDATE public.merge_players
  SET coins = coins + v_reward, updated_at = now()
  WHERE user_id = p_user_id
  RETURNING coins INTO v_coins;

  v_next := public.merge_issue_orders(p_user_id);

  RETURN jsonb_build_object(
    'delivered', true,
    'order_id', v_order_id,
    'coins_awarded', v_reward,
    'coins', v_coins,
    'new_order_ids', to_jsonb(v_next)
  );
END
$$;

REVOKE ALL ON FUNCTION public.merge_max_open_orders() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_issue_orders(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_handle_order_delivered(uuid, uuid, jsonb)
  FROM PUBLIC, anon, authenticated;

COMMIT;

-- Verify:
-- Not callable by the app (expect false for each):
-- SELECT has_function_privilege('authenticated', 'public.merge_issue_orders(uuid)', 'EXECUTE'),
--        has_function_privilege('authenticated', 'public.merge_handle_order_delivered(uuid,uuid,jsonb)', 'EXECUTE');
-- As a signed-in user: merge_get_state() returns up to 3 active orders; deliver one with
-- merge_emit_event('order_delivered', '{"order_id": "...", "items": [...]}', '<uuid>').
-- Run the Supabase advisors afterwards (security and performance).
