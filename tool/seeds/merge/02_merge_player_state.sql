-- #251 Lume Merge: player state, event pipeline and RPCs.
-- Epic #247. Idempotent. One transaction. Rollback: 02_merge_player_state.rollback.sql.
-- Depends on 01_merge_catalog.sql (#250). Apply 03_merge_orders.sql (#268) and then
-- 04_merge_museum.sql (#269), 05_merge_learning_energy.sql (#270) and
-- 06_merge_energy.sql (#267) right after it: the dispatcher, the energy helpers
-- and merge_get_state call functions defined there.
-- DO NOT apply without owner go-ahead. Dry-run with BEGIN + RAISE EXCEPTION.
--
-- All player writes are backend events. The app has SELECT on its own rows and
-- one write path: merge_emit_event. Handlers are internal functions that the
-- app cannot call. This ticket ships the dispatcher and the board_saved
-- handler; the energy, orders, museum and learning handlers arrive in #267-#270.
--
-- The constants below are placeholders until 06_merge_energy.sql (#267), which
-- replaces them with values read from one config.
--
-- Trust: in the MVP the board snapshot comes from the client and
-- merge_discoveries is derived from it, so a modified client can mark any
-- catalog item as discovered. Treat discoveries as album and analytics data,
-- not as a reward or progression gate, until they are derived from merge or
-- spawn events on the server.

BEGIN;

-- ---------------------------------------------------------------------------
-- Tuning constants (replaced by #267 when the energy system lands).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.merge_energy_cap()
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$ SELECT 100 $$;

-- Seconds to regenerate one point of energy.
CREATE OR REPLACE FUNCTION public.merge_energy_regen_seconds()
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$ SELECT 300 $$;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

-- One row per player. board_snapshot is {"version": 1, "cells": [63 x (null |
-- {"chain": text, "level": 1..8})]}, row-major on the 7x9 board.
CREATE TABLE IF NOT EXISTS public.merge_players (
  user_id           uuid PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
  board_snapshot    jsonb       NOT NULL DEFAULT '{}'::jsonb
    CHECK (jsonb_typeof(board_snapshot) = 'object'),
  energy            integer     NOT NULL DEFAULT 0 CHECK (energy >= 0),
  energy_updated_at timestamptz NOT NULL DEFAULT now(),
  coins             integer     NOT NULL DEFAULT 0 CHECK (coins >= 0),
  museum_stage      smallint    NOT NULL DEFAULT 1 CHECK (museum_stage BETWEEN 1 AND 5),
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

-- Every state change is an event. Unique (user_id, idempotency_key) makes a
-- replay return the first result: the client sends its own id for app events;
-- triggers use 'trigger:<source>:<reference>'.
CREATE TABLE IF NOT EXISTS public.merge_events (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         uuid        NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  type            text        NOT NULL,
  payload         jsonb       NOT NULL DEFAULT '{}'::jsonb,
  idempotency_key text        NOT NULL,
  origin          text        NOT NULL CHECK (origin IN ('app', 'trigger', 'system')),
  result          jsonb,
  created_at      timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, idempotency_key)
);

CREATE TABLE IF NOT EXISTS public.merge_player_orders (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      uuid        NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  order_id     uuid        NOT NULL REFERENCES public.merge_orders (id) ON DELETE CASCADE,
  status       text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'delivered')),
  assigned_at  timestamptz NOT NULL DEFAULT now(),
  delivered_at timestamptz,
  UNIQUE (user_id, order_id)
);

CREATE TABLE IF NOT EXISTS public.merge_discoveries (
  user_id       uuid        NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  item_id       uuid        NOT NULL REFERENCES public.merge_items (id) ON DELETE CASCADE,
  event_id      uuid        REFERENCES public.merge_events (id) ON DELETE SET NULL,
  discovered_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, item_id)
);

-- Append-only energy history. Written by the energy handlers (#267, #270).
CREATE TABLE IF NOT EXISTS public.merge_energy_ledger (
  id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id       uuid        NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
  event_id      uuid        REFERENCES public.merge_events (id) ON DELETE SET NULL,
  delta         integer     NOT NULL,
  reason        text        NOT NULL,
  balance_after integer     NOT NULL CHECK (balance_after >= 0),
  created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS merge_player_orders_order_id_idx ON public.merge_player_orders (order_id);
CREATE INDEX IF NOT EXISTS merge_discoveries_item_id_idx ON public.merge_discoveries (item_id);
CREATE INDEX IF NOT EXISTS merge_discoveries_event_id_idx ON public.merge_discoveries (event_id);
CREATE INDEX IF NOT EXISTS merge_energy_ledger_user_created_idx
  ON public.merge_energy_ledger (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS merge_energy_ledger_event_id_idx ON public.merge_energy_ledger (event_id);

-- ---------------------------------------------------------------------------
-- RLS: own rows, read-only for the app. Writes happen in handlers only.
-- ---------------------------------------------------------------------------
ALTER TABLE public.merge_players       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.merge_events        ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.merge_player_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.merge_discoveries   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.merge_energy_ledger ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Players read own merge_players" ON public.merge_players;
CREATE POLICY "Players read own merge_players"
  ON public.merge_players FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Players read own merge_events" ON public.merge_events;
CREATE POLICY "Players read own merge_events"
  ON public.merge_events FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Players read own merge_player_orders" ON public.merge_player_orders;
CREATE POLICY "Players read own merge_player_orders"
  ON public.merge_player_orders FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Players read own merge_discoveries" ON public.merge_discoveries;
CREATE POLICY "Players read own merge_discoveries"
  ON public.merge_discoveries FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Players read own merge_energy_ledger" ON public.merge_energy_ledger;
CREATE POLICY "Players read own merge_energy_ledger"
  ON public.merge_energy_ledger FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

REVOKE ALL ON public.merge_players, public.merge_events, public.merge_player_orders,
  public.merge_discoveries, public.merge_energy_ledger FROM anon, authenticated;
GRANT SELECT ON public.merge_players, public.merge_events, public.merge_player_orders,
  public.merge_discoveries, public.merge_energy_ledger TO authenticated;

-- Realtime: the client watches its own merge_players row.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime')
     AND NOT EXISTS (
       SELECT 1 FROM pg_publication_tables
       WHERE pubname = 'supabase_realtime'
         AND schemaname = 'public'
         AND tablename = 'merge_players'
     )
  THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.merge_players;
  END IF;
END
$$;

-- ---------------------------------------------------------------------------
-- Internal helpers and handlers (not callable by the app).
-- ---------------------------------------------------------------------------

-- Creates the player row on first use, with full energy.
CREATE OR REPLACE FUNCTION public.merge_ensure_player(p_user_id uuid)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  INSERT INTO public.merge_players (user_id, energy, energy_updated_at)
  VALUES (p_user_id, public.merge_energy_cap(), now())
  ON CONFLICT (user_id) DO NOTHING;
$$;

-- Energy regenerated from the server clock. Energy above the cap (from grants)
-- is never reduced; below the cap, whole regen intervals are credited and the
-- remainder of the current interval is kept.
CREATE OR REPLACE FUNCTION public.merge_recompute_energy(
  p_energy integer,
  p_updated_at timestamptz,
  p_now timestamptz,
  OUT energy integer,
  OUT energy_updated_at timestamptz
)
LANGUAGE plpgsql
IMMUTABLE
SET search_path = public, pg_temp
AS $$
DECLARE
  v_cap integer := public.merge_energy_cap();
  v_regen integer := public.merge_energy_regen_seconds();
  v_gained integer;
BEGIN
  IF p_energy >= v_cap THEN
    energy := p_energy;
    energy_updated_at := p_now;
    RETURN;
  END IF;

  v_gained := GREATEST(0, floor(extract(epoch FROM (p_now - p_updated_at)) / v_regen))::integer;
  energy := LEAST(v_cap, p_energy + v_gained);
  IF energy >= v_cap THEN
    energy_updated_at := p_now;
  ELSE
    energy_updated_at := p_updated_at + make_interval(secs => v_gained * v_regen);
  END IF;
END
$$;

-- board_saved: stores the snapshot (trusted in the MVP; version, shape and
-- catalog checked) and records the items now on the board as discoveries.
-- Only {version, cells[{chain, level}]} is stored, never the raw input.
-- payload: {"board": {"version": 1, "cells": [...63...]}}
CREATE OR REPLACE FUNCTION public.merge_handle_board_saved(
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
  v_board jsonb := p_payload -> 'board';
  v_cells jsonb;
  v_clean_cells jsonb;
  v_clean_board jsonb;
  v_invalid integer;
  v_new_items uuid[];
BEGIN
  IF v_board IS NULL OR jsonb_typeof(v_board) <> 'object'
     OR COALESCE(jsonb_typeof(v_board -> 'cells'), '') <> 'array' THEN
    RAISE EXCEPTION 'invalid board snapshot: expected an object with cells' USING ERRCODE = '22023';
  END IF;
  IF v_board -> 'version' IS DISTINCT FROM to_jsonb(1) THEN
    RAISE EXCEPTION 'invalid board snapshot: unsupported version' USING ERRCODE = '22023';
  END IF;
  IF jsonb_array_length(v_board -> 'cells') <> 63 THEN
    RAISE EXCEPTION 'invalid board snapshot: expected 63 cells' USING ERRCODE = '22023';
  END IF;
  v_cells := v_board -> 'cells';

  SELECT count(*) INTO v_invalid
  FROM jsonb_array_elements(v_cells) AS c(cell)
  WHERE jsonb_typeof(c.cell) <> 'null'
    AND NOT CASE
      WHEN jsonb_typeof(c.cell) = 'object'
        AND jsonb_typeof(c.cell -> 'chain') = 'string'
        AND jsonb_typeof(c.cell -> 'level') = 'number'
      THEN EXISTS (
        SELECT 1 FROM public.merge_items i
        WHERE i.chain = c.cell ->> 'chain'
          AND i.level = (c.cell ->> 'level')::numeric
      )
      ELSE false
    END;

  IF v_invalid > 0 THEN
    RAISE EXCEPTION 'invalid board snapshot: % cell(s) not in the catalog', v_invalid
      USING ERRCODE = '22023';
  END IF;

  -- Rebuild the snapshot so unknown keys never reach the table.
  SELECT jsonb_agg(
           CASE
             WHEN jsonb_typeof(c.cell) = 'null' THEN 'null'::jsonb
             ELSE jsonb_build_object(
               'chain', c.cell ->> 'chain',
               'level', (c.cell ->> 'level')::numeric::integer
             )
           END
           ORDER BY c.ord
         )
  INTO v_clean_cells
  FROM jsonb_array_elements(v_cells) WITH ORDINALITY AS c(cell, ord);
  v_clean_board := jsonb_build_object('version', 1, 'cells', v_clean_cells);

  UPDATE public.merge_players
  SET board_snapshot = v_clean_board, updated_at = now()
  WHERE user_id = p_user_id
    AND board_snapshot IS DISTINCT FROM v_clean_board;

  WITH found AS (
    SELECT DISTINCT i.id
    FROM jsonb_array_elements(v_clean_cells) AS c(cell)
    JOIN public.merge_items i
      ON i.chain = c.cell ->> 'chain'
     AND i.level = (c.cell ->> 'level')::numeric
    WHERE jsonb_typeof(c.cell) = 'object'
  ),
  inserted AS (
    INSERT INTO public.merge_discoveries (user_id, item_id, event_id)
    SELECT p_user_id, f.id, p_event_id FROM found f
    ON CONFLICT (user_id, item_id) DO NOTHING
    RETURNING item_id
  )
  SELECT COALESCE(array_agg(item_id), ARRAY[]::uuid[]) INTO v_new_items FROM inserted;

  RETURN jsonb_build_object(
    'saved', true,
    'new_discovery_item_ids', to_jsonb(v_new_items)
  );
END
$$;

-- Dispatcher: records the event and runs its handler in the same transaction.
-- A repeated (user, idempotency key) returns the first result without running
-- the handler again. A failing handler rolls back the event with it.
CREATE OR REPLACE FUNCTION public.merge_dispatch_event(
  p_user_id uuid,
  p_type text,
  p_payload jsonb,
  p_idempotency_key text,
  p_origin text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_event_id uuid;
  v_result jsonb;
  v_type text;
BEGIN
  INSERT INTO public.merge_events (user_id, type, payload, idempotency_key, origin)
  VALUES (p_user_id, p_type, COALESCE(p_payload, '{}'::jsonb), p_idempotency_key, p_origin)
  ON CONFLICT (user_id, idempotency_key) DO NOTHING
  RETURNING id INTO v_event_id;

  IF v_event_id IS NULL THEN
    SELECT e.type, e.result INTO v_type, v_result
    FROM public.merge_events e
    WHERE e.user_id = p_user_id AND e.idempotency_key = p_idempotency_key;
    -- A reused key must be the same kind of event, not a client bug.
    IF v_type IS DISTINCT FROM p_type THEN
      RAISE EXCEPTION 'idempotency key already used by a % event', v_type
        USING ERRCODE = '22023';
    END IF;
    RETURN COALESCE(v_result, '{}'::jsonb);
  END IF;

  PERFORM public.merge_ensure_player(p_user_id);

  -- A searched CASE: the operand form does not accept a list after WHEN.
  v_result := CASE
    WHEN p_type = 'board_saved' THEN public.merge_handle_board_saved(p_user_id, v_event_id, p_payload)
    WHEN p_type = 'spawn_requested' THEN public.merge_handle_spawn_requested(p_user_id, v_event_id, p_payload)
    WHEN p_type = 'order_delivered' THEN public.merge_handle_order_delivered(p_user_id, v_event_id, p_payload)
    WHEN p_type IN ('card_read', 'submodule_completed', 'minigame_completed',
                    'daily_challenge_completed', 'review_completed')
      THEN public.merge_handle_learning_event(p_user_id, v_event_id, p_type, p_payload)
    WHEN p_type = 'stage_unlock_requested' THEN public.merge_handle_stage_unlock_requested(p_user_id, v_event_id, p_payload)
    ELSE NULL
  END;

  IF v_result IS NULL THEN
    RAISE EXCEPTION 'unknown merge event type: %', p_type USING ERRCODE = '22023';
  END IF;

  UPDATE public.merge_events SET result = v_result WHERE id = v_event_id;
  RETURN v_result;
END
$$;

-- ---------------------------------------------------------------------------
-- App RPCs
-- ---------------------------------------------------------------------------

-- State for the signed-in player, created on first use. Energy is recomputed
-- from the server clock and persisted only when it changed.
CREATE OR REPLACE FUNCTION public.merge_get_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_now timestamptz := now();
  v_player public.merge_players%ROWTYPE;
  v_energy integer;
  v_energy_at timestamptz;
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'not authenticated' USING ERRCODE = '42501';
  END IF;

  PERFORM public.merge_ensure_player(v_user);

  SELECT * INTO v_player FROM public.merge_players WHERE user_id = v_user FOR UPDATE;

  -- Top up the active orders (03_merge_orders.sql); a no-op when already full.
  PERFORM public.merge_issue_orders(v_user);

  SELECT r.energy, r.energy_updated_at INTO v_energy, v_energy_at
  FROM public.merge_recompute_energy(v_player.energy, v_player.energy_updated_at, v_now) r;

  IF v_energy <> v_player.energy THEN
    UPDATE public.merge_players
    SET energy = v_energy, energy_updated_at = v_energy_at, updated_at = v_now
    WHERE user_id = v_user;
    v_player.energy := v_energy;
    v_player.energy_updated_at := v_energy_at;
  END IF;

  RETURN jsonb_build_object(
    'board_snapshot', v_player.board_snapshot,
    'energy', v_player.energy,
    'energy_max', public.merge_energy_cap(),
    'energy_updated_at', v_player.energy_updated_at,
    'energy_regen_seconds', public.merge_energy_regen_seconds(),
    'coins', v_player.coins,
    'museum_stage', v_player.museum_stage,
    'unlocks', public.merge_unlocked_keys(v_player.museum_stage),
    'orders', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'order_id', o.order_id,
        'status', o.status,
        'assigned_at', o.assigned_at,
        'delivered_at', o.delivered_at
      ) ORDER BY o.assigned_at, o.id)
      FROM public.merge_player_orders o WHERE o.user_id = v_user
    ), '[]'::jsonb),
    'discoveries', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'item_id', d.item_id,
        'discovered_at', d.discovered_at
      ) ORDER BY d.discovered_at, d.item_id)
      FROM public.merge_discoveries d WHERE d.user_id = v_user
    ), '[]'::jsonb),
    'server_time', v_now
  );
END
$$;

-- The only app write. Event types the app may emit are listed in v_app_types;
-- extend it when a later ticket adds an app event.
CREATE OR REPLACE FUNCTION public.merge_emit_event(
  p_type text,
  p_payload jsonb,
  p_event_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_app_types text[] := ARRAY['board_saved', 'spawn_requested', 'order_delivered', 'stage_unlock_requested'];
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'not authenticated' USING ERRCODE = '42501';
  END IF;
  IF p_event_id IS NULL THEN
    RAISE EXCEPTION 'event id is required' USING ERRCODE = '22023';
  END IF;
  IF p_type IS NULL OR NOT (p_type = ANY (v_app_types)) THEN
    RAISE EXCEPTION 'event type not allowed from the app: %', p_type USING ERRCODE = '42501';
  END IF;
  IF p_payload IS NULL OR jsonb_typeof(p_payload) <> 'object'
     OR pg_column_size(p_payload) > 65536 THEN
    RAISE EXCEPTION 'invalid event payload' USING ERRCODE = '22023';
  END IF;

  RETURN public.merge_dispatch_event(v_user, p_type, p_payload, p_event_id::text, 'app');
END
$$;

-- Whole catalog in one call: {"items": [...], "orders": [...], "museum_stages": [...]}.
-- Runs as the caller, so the read-only catalog RLS applies.
CREATE OR REPLACE FUNCTION public.merge_get_catalog()
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path = public, pg_temp
AS $$
  SELECT jsonb_build_object(
    'items', COALESCE((
      SELECT jsonb_agg(to_jsonb(i) ORDER BY i.chain, i.level) FROM public.merge_items i
    ), '[]'::jsonb),
    'orders', COALESCE((
      SELECT jsonb_agg(to_jsonb(o) ORDER BY o.slug) FROM public.merge_orders o
    ), '[]'::jsonb),
    'museum_stages', COALESCE((
      SELECT jsonb_agg(to_jsonb(s) ORDER BY s.stage) FROM public.merge_museum_stages s
    ), '[]'::jsonb)
  );
$$;

-- ---------------------------------------------------------------------------
-- Function privileges. New functions default to EXECUTE for PUBLIC and, on
-- Supabase, for anon and authenticated, so revoke explicitly.
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.merge_energy_cap() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_energy_regen_seconds() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_ensure_player(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_recompute_energy(integer, timestamptz, timestamptz)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_handle_board_saved(uuid, uuid, jsonb)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_dispatch_event(uuid, text, jsonb, text, text)
  FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.merge_get_state() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.merge_emit_event(text, jsonb, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.merge_get_catalog() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.merge_get_state() TO authenticated;
GRANT EXECUTE ON FUNCTION public.merge_emit_event(text, jsonb, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.merge_get_catalog() TO authenticated;

COMMIT;

-- Verify:
-- Tables exist with RLS on (expect 5 rows, all true):
-- SELECT relname, relrowsecurity FROM pg_class
-- WHERE relname IN ('merge_players','merge_events','merge_player_orders','merge_discoveries','merge_energy_ledger');
-- Not writable from the app (expect false for each):
-- SELECT has_table_privilege('authenticated', 'public.merge_players', 'INSERT'),
--        has_table_privilege('authenticated', 'public.merge_players', 'UPDATE'),
--        has_table_privilege('authenticated', 'public.merge_events', 'INSERT');
-- Handlers are not callable by the app (expect false for each):
-- SELECT has_function_privilege('authenticated', 'public.merge_dispatch_event(uuid,text,jsonb,text,text)', 'EXECUTE'),
--        has_function_privilege('authenticated', 'public.merge_handle_board_saved(uuid,uuid,jsonb)', 'EXECUTE');
-- App RPCs: authenticated true, anon false:
-- SELECT has_function_privilege('authenticated', 'public.merge_emit_event(text,jsonb,uuid)', 'EXECUTE'),
--        has_function_privilege('anon', 'public.merge_emit_event(text,jsonb,uuid)', 'EXECUTE');
-- As a signed-in user (set request.jwt.claims): merge_get_state() creates the row once;
-- merge_emit_event('board_saved', '{"board": {...}}', '<uuid>') twice returns the same result
-- and leaves one merge_events row and one set of merge_discoveries rows.
-- Run the Supabase advisors afterwards (security and performance).
