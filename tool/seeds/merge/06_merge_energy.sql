-- #267 Lume Merge: energy system.
-- Epic #247. Idempotent. One transaction. Rollback: 06_merge_energy.rollback.sql.
-- Depends on 01_merge_catalog.sql (#250), 02_merge_player_state.sql (#251) and
-- 04_merge_museum.sql (#269, the unlocked generators). Apply it right after 05: the 02
-- dispatcher calls the handlers defined here, and 02 and 05 call the config below.
-- DO NOT apply without owner go-ahead. Dry-run with BEGIN + RAISE EXCEPTION. Tests:
-- tests/06_merge_energy_test.sql (rolls back).
--
-- Energy is the only limit on spawning, and the server is the only judge of it.
--
--  * One config. merge_energy_config() holds every number: the cap, the seconds
--    to regenerate one point, the energy a spawn costs and the rules of each
--    source that grants energy. Change a value there and nothing else. The
--    values are starting hypotheses, not validated balance.
--  * Regeneration is computed from the server clock (merge_recompute_energy in
--    02), so it keeps going while the app is closed: nothing runs in the
--    background, the next read or write credits the whole intervals that
--    passed. Earned energy may exceed the cap and is never reduced by it.
--  * spawn_requested spends energy and returns a level-1 item. It is rejected
--    (spawned = false) at zero energy or for a generator the museum has not
--    unlocked. Like every event it is idempotent: replaying the same event id
--    returns the first result and spends nothing.
--  * merge_grant_energy is the one place that adds energy. It applies the
--    rules of the source: a daily limit (per day in America/Sao_Paulo, the
--    backend's day) and an optional lifetime limit, which makes a source
--    one-time when it equals the amount. The learning handler uses it.
--  * The HUD needs no new channel: every handler updates the player's
--    merge_players row, which is in the supabase_realtime publication (02), so
--    earned or spent energy reaches the app without an app call.

BEGIN;

-- ---------------------------------------------------------------------------
-- The config.
-- ---------------------------------------------------------------------------

-- {"cap", "regen_seconds", "spawn_cost", "sources": {<source>: {"amount",
-- "daily_cap", "lifetime_cap"}}}. A missing daily_cap or lifetime_cap means no
-- limit. Source names are the event types of the learning handlers.
CREATE OR REPLACE FUNCTION public.merge_energy_config()
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$
  SELECT jsonb_build_object(
    'cap', 100,
    'regen_seconds', 120,
    'spawn_cost', 1,
    'sources', jsonb_build_object(
      'card_read',                 jsonb_build_object('amount', 2,  'daily_cap', 10),
      'submodule_completed',       jsonb_build_object('amount', 10, 'daily_cap', 50),
      'minigame_completed',        jsonb_build_object('amount', 5,  'daily_cap', 25),
      'daily_challenge_completed', jsonb_build_object('amount', 15, 'daily_cap', 15),
      'review_completed',          jsonb_build_object('amount', 10, 'daily_cap', 30)
    )
  )
$$;

-- Energy above which regeneration stops. Earned energy may go over it.
CREATE OR REPLACE FUNCTION public.merge_energy_cap()
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$ SELECT (public.merge_energy_config() ->> 'cap')::integer $$;

-- Seconds to regenerate one point of energy.
CREATE OR REPLACE FUNCTION public.merge_energy_regen_seconds()
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$ SELECT (public.merge_energy_config() ->> 'regen_seconds')::integer $$;

-- Energy one spawn costs.
CREATE OR REPLACE FUNCTION public.merge_energy_spawn_cost()
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$ SELECT (public.merge_energy_config() ->> 'spawn_cost')::integer $$;

-- The rule of one source: no row for an unknown source.
CREATE OR REPLACE FUNCTION public.merge_energy_rule(p_source text)
RETURNS TABLE (amount integer, daily_cap integer, lifetime_cap integer)
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$
  SELECT (r.rule ->> 'amount')::integer,
         (r.rule ->> 'daily_cap')::integer,
         (r.rule ->> 'lifetime_cap')::integer
  FROM (SELECT public.merge_energy_config() -> 'sources' -> p_source AS rule) r
  WHERE r.rule IS NOT NULL
$$;

-- The learning sources, as 05 and its tests have always read them.
CREATE OR REPLACE FUNCTION public.merge_learning_energy_config()
RETURNS TABLE (source text, amount integer, daily_cap integer)
LANGUAGE sql
IMMUTABLE
SET search_path = public, pg_temp
AS $$
  SELECT s.key,
         (s.value ->> 'amount')::integer,
         (s.value ->> 'daily_cap')::integer
  FROM jsonb_each(public.merge_energy_config() -> 'sources') s
  WHERE s.key IN ('card_read', 'submodule_completed', 'minigame_completed',
                  'daily_challenge_completed', 'review_completed')
$$;

-- ---------------------------------------------------------------------------
-- Grants.
-- ---------------------------------------------------------------------------

-- Adds the energy of p_source to the player, within the rules of that source.
-- p_reason is the ledger reason and also what the limits count, so two ledger
-- reasons never share a limit. Grants min(amount, room left today, room left
-- for the lifetime). Result: {"granted": n, "energy": total}, or granted 0
-- with a reason (daily_cap, lifetime_cap, no_player). The regeneration is
-- credited first, so a grant never swallows energy that was already earned.
-- Callers hold no lock: the player row is locked here, which serializes with
-- merge_get_state and the other handlers of the same player.
CREATE OR REPLACE FUNCTION public.merge_grant_energy(
  p_user_id uuid,
  p_event_id uuid,
  p_source text,
  p_reason text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_amount integer;
  v_daily integer;
  v_lifetime integer;
  v_today date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
  v_given_today integer;
  v_given_total integer;
  v_grant integer;
  v_player public.merge_players%ROWTYPE;
  v_energy integer;
  v_energy_at timestamptz;
BEGIN
  SELECT r.amount, r.daily_cap, r.lifetime_cap INTO v_amount, v_daily, v_lifetime
  FROM public.merge_energy_rule(p_source) r;
  IF v_amount IS NULL THEN
    RAISE EXCEPTION 'unknown energy source: %', p_source USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_player FROM public.merge_players WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('granted', 0, 'reason', 'no_player');
  END IF;

  SELECT COALESCE(sum(l.delta), 0),
         COALESCE(sum(l.delta) FILTER (
           WHERE (l.created_at AT TIME ZONE 'America/Sao_Paulo')::date = v_today), 0)
  INTO v_given_total, v_given_today
  FROM public.merge_energy_ledger l
  WHERE l.user_id = p_user_id AND l.reason = p_reason;

  v_grant := v_amount;
  IF v_daily IS NOT NULL THEN
    v_grant := LEAST(v_grant, GREATEST(0, v_daily - v_given_today));
  END IF;
  IF v_lifetime IS NOT NULL THEN
    v_grant := LEAST(v_grant, GREATEST(0, v_lifetime - v_given_total));
  END IF;

  IF v_grant = 0 THEN
    RETURN jsonb_build_object(
      'granted', 0,
      'reason', CASE
        WHEN v_lifetime IS NOT NULL AND v_given_total >= v_lifetime THEN 'lifetime_cap'
        ELSE 'daily_cap'
      END,
      'energy', v_player.energy
    );
  END IF;

  SELECT r.energy, r.energy_updated_at INTO v_energy, v_energy_at
  FROM public.merge_recompute_energy(v_player.energy, v_player.energy_updated_at, now()) r;
  v_energy := v_energy + v_grant;

  UPDATE public.merge_players
  SET energy = v_energy, energy_updated_at = v_energy_at, updated_at = now()
  WHERE user_id = p_user_id;

  INSERT INTO public.merge_energy_ledger (user_id, event_id, delta, reason, balance_after)
  VALUES (p_user_id, p_event_id, v_grant, p_reason, v_energy);

  RETURN jsonb_build_object('granted', v_grant, 'energy', v_energy);
END
$$;

-- Handler for the five learning event types. payload: {"source": text,
-- "reference": text}, informational. The amount and the limits are the rules
-- of the event type in merge_energy_config().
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
BEGIN
  IF p_type NOT IN ('card_read', 'submodule_completed', 'minigame_completed',
                    'daily_challenge_completed', 'review_completed') THEN
    RAISE EXCEPTION 'unknown learning event type: %', p_type USING ERRCODE = '22023';
  END IF;
  RETURN public.merge_grant_energy(p_user_id, p_event_id, p_type, 'learning:' || p_type);
END
$$;

-- ---------------------------------------------------------------------------
-- Spawning.
-- ---------------------------------------------------------------------------

-- spawn_requested: spends the spawn cost and returns a level-1 item of the
-- generator, picked on the server among the chains it spawns.
-- payload: {"generator": "easel" | "globe"}.
-- Result, spawned: {"spawned": true, "item": {"item_id", "chain", "level"},
-- "energy": n, "energy_updated_at": ts}.
-- Result, rejected: {"spawned": false, "reason": "no_energy" | "generator_locked",
-- "energy": n}. A rejection is recorded like any result, so replaying the event
-- id returns it again and the app uses a new id for its next try.
-- A payload without a known generator is a client bug and raises.
CREATE OR REPLACE FUNCTION public.merge_handle_spawn_requested(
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
  v_generator text := p_payload ->> 'generator';
  v_cost integer := public.merge_energy_spawn_cost();
  v_now timestamptz := now();
  v_player public.merge_players%ROWTYPE;
  v_energy integer;
  v_energy_at timestamptz;
  v_item public.merge_items%ROWTYPE;
BEGIN
  IF v_generator IS NULL OR v_generator NOT IN ('easel', 'globe') THEN
    RAISE EXCEPTION 'invalid spawn generator: %', COALESCE(v_generator, 'null')
      USING ERRCODE = '22023';
  END IF;

  -- Serialize with merge_get_state and the other handlers for this player.
  SELECT * INTO v_player FROM public.merge_players WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'no merge player for %', p_user_id USING ERRCODE = '22023';
  END IF;

  SELECT r.energy, r.energy_updated_at INTO v_energy, v_energy_at
  FROM public.merge_recompute_energy(v_player.energy, v_player.energy_updated_at, v_now) r;

  IF NOT (public.merge_unlocked_keys(v_player.museum_stage) ? ('generator:' || v_generator)) THEN
    RETURN jsonb_build_object(
      'spawned', false, 'reason', 'generator_locked', 'energy', v_energy);
  END IF;

  IF v_energy < v_cost THEN
    RETURN jsonb_build_object('spawned', false, 'reason', 'no_energy', 'energy', v_energy);
  END IF;

  SELECT * INTO v_item
  FROM public.merge_items i
  WHERE i.generator = v_generator AND i.level = 1
  ORDER BY random()
  LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'no level-1 item for generator %', v_generator USING ERRCODE = '22023';
  END IF;

  -- Spending from the cap or above it starts the regeneration clock now, which
  -- merge_recompute_energy already returned as v_energy_at.
  v_energy := v_energy - v_cost;

  UPDATE public.merge_players
  SET energy = v_energy, energy_updated_at = v_energy_at, updated_at = v_now
  WHERE user_id = p_user_id;

  INSERT INTO public.merge_energy_ledger (user_id, event_id, delta, reason, balance_after)
  VALUES (p_user_id, p_event_id, -v_cost, 'spawn:' || v_generator, v_energy);

  RETURN jsonb_build_object(
    'spawned', true,
    'item', jsonb_build_object('item_id', v_item.id, 'chain', v_item.chain, 'level', v_item.level),
    'energy', v_energy,
    'energy_updated_at', v_energy_at
  );
END
$$;

-- ---------------------------------------------------------------------------
-- Function privileges: internal only, the app reaches them through
-- merge_emit_event (spawn_requested is on its list of app event types).
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.merge_energy_config() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_energy_cap() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_energy_regen_seconds() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_energy_spawn_cost() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_energy_rule(text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_learning_energy_config() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_grant_energy(uuid, uuid, text, text)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_handle_learning_event(uuid, uuid, text, jsonb)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.merge_handle_spawn_requested(uuid, uuid, jsonb)
  FROM PUBLIC, anon, authenticated;

COMMIT;

-- Verify:
-- The config reads back (expect cap 100, regen 120, spawn cost 1):
-- SELECT public.merge_energy_cap(), public.merge_energy_regen_seconds(), public.merge_energy_spawn_cost();
-- Not callable by the app (expect false for each):
-- SELECT has_function_privilege('authenticated', 'public.merge_grant_energy(uuid,uuid,text,text)', 'EXECUTE'),
--        has_function_privilege('authenticated', 'public.merge_handle_spawn_requested(uuid,uuid,jsonb)', 'EXECUTE'),
--        has_function_privilege('authenticated', 'public.merge_energy_config()', 'EXECUTE');
-- merge_players is in the Realtime publication (expect one row):
-- SELECT tablename FROM pg_publication_tables
-- WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'merge_players';
-- As a signed-in user: merge_emit_event('spawn_requested', '{"generator": "easel"}', '<uuid>')
-- twice returns the same item and leaves one 'spawn:easel' row in merge_energy_ledger.
-- Run the Supabase advisors afterwards (security and performance).
