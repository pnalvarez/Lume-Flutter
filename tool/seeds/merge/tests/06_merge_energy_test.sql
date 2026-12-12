-- Tests for 06_merge_energy.sql (#267). Run after 01 to 06 on a dev or branch
-- database, never on production data. Everything runs in one transaction that
-- is rolled back at the end. Any failed ASSERT aborts with the failing message.
--
--   psql "$DEV_DATABASE_URL" -f tool/seeds/merge/tests/06_merge_energy_test.sql

BEGIN;

-- Handlers called directly still need the event row the ledger points to.
CREATE FUNCTION pg_temp.new_event(p_user uuid, p_type text)
RETURNS uuid
LANGUAGE sql
AS $$
  INSERT INTO public.merge_events (user_id, type, payload, idempotency_key, origin)
  VALUES (p_user, p_type, '{}'::jsonb, gen_random_uuid()::text, 'app')
  RETURNING id
$$;

DO $test$
DECLARE
  v_user uuid := gen_random_uuid();
  v_nomerge uuid := gen_random_uuid();
  v_event uuid;
  v_event2 uuid;
  v_result jsonb;
  v_again jsonb;
  v_state jsonb;
  v_energy integer;
  v_at timestamptz;
  v_rows integer;
  v_caught boolean;
  v_cap integer := public.merge_energy_cap();
  v_regen integer := public.merge_energy_regen_seconds();
  i integer;
BEGIN
  INSERT INTO auth.users (id, email) VALUES
    (v_user, 'merge-energy-test-1@example.invalid'),
    (v_nomerge, 'merge-energy-test-2@example.invalid');
  PERFORM set_config('request.jwt.claim.sub', v_user::text, true);
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_user, 'role', 'authenticated')::text, true);

  -- 0. The config: 1 energy per 2 minutes up to 100, a spawn costs 1.
  ASSERT v_cap = 100, 'cap is 100';
  ASSERT v_regen = 120, 'one energy per 120 seconds';
  ASSERT public.merge_energy_spawn_cost() = 1, 'a spawn costs 1';
  ASSERT NOT has_function_privilege('authenticated',
    'public.merge_handle_spawn_requested(uuid,uuid,jsonb)', 'EXECUTE'), 'the handler is internal';
  ASSERT NOT has_function_privilege('authenticated',
    'public.merge_grant_energy(uuid,uuid,text,text)', 'EXECUTE'), 'the grant is internal';

  v_state := public.merge_get_state();
  ASSERT (v_state ->> 'energy_regen_seconds')::int = v_regen, 'the state reports the regeneration';
  ASSERT (v_state ->> 'energy_max')::int = v_cap, 'the state reports the cap';

  -- 1. Spawning spends one energy and returns a level-1 item of the generator.
  UPDATE public.merge_players SET energy = 50, energy_updated_at = now() WHERE user_id = v_user;
  v_event := gen_random_uuid();
  v_result := public.merge_emit_event('spawn_requested', '{"generator": "easel"}'::jsonb, v_event);
  ASSERT (v_result -> 'result' ->> 'spawned')::boolean OR (v_result ->> 'spawned')::boolean,
    'the spawn succeeds: ' || v_result::text;
  v_result := COALESCE(v_result -> 'result', v_result);
  ASSERT (v_result -> 'item' ->> 'level')::int = 1, 'the item is level 1';
  ASSERT EXISTS (
    SELECT 1 FROM public.merge_items i
    WHERE i.generator = 'easel' AND i.level = 1
      AND i.chain = v_result -> 'item' ->> 'chain'),
    'the item belongs to the easel';
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = 49, 'energy is 49 after one spawn, got ' || v_energy;
  ASSERT (v_result ->> 'energy')::int = 49, 'the result reports the new energy';

  -- 2. Replaying the event id returns the first result and spends nothing.
  v_again := public.merge_emit_event('spawn_requested', '{"generator": "easel"}'::jsonb, v_event);
  ASSERT COALESCE(v_again -> 'result', v_again) = v_result, 'a replay returns the first result';
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = 49, 'a replay does not spend again, got ' || v_energy;
  SELECT count(*) INTO v_rows FROM public.merge_energy_ledger
  WHERE user_id = v_user AND reason = 'spawn:easel';
  ASSERT v_rows = 1, 'one ledger row for the spawn';
  ASSERT (SELECT delta FROM public.merge_energy_ledger
          WHERE user_id = v_user AND reason = 'spawn:easel') = -1, 'the ledger records -1';

  -- 3. A new event id spends again.
  PERFORM public.merge_emit_event('spawn_requested', '{"generator": "easel"}'::jsonb, gen_random_uuid());
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = 48, 'a new event spends again, got ' || v_energy;

  -- 4. A generator the museum has not unlocked is rejected and costs nothing.
  v_result := public.merge_handle_spawn_requested(v_user, pg_temp.new_event(v_user, 'spawn_requested'), '{"generator": "globe"}'::jsonb);
  ASSERT NOT (v_result ->> 'spawned')::boolean AND v_result ->> 'reason' = 'generator_locked',
    'the globe is locked at stage 1';
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = 48, 'a locked generator costs nothing';
  UPDATE public.merge_players SET museum_stage = 2 WHERE user_id = v_user;
  v_result := public.merge_handle_spawn_requested(v_user, pg_temp.new_event(v_user, 'spawn_requested'), '{"generator": "globe"}'::jsonb);
  ASSERT (v_result ->> 'spawned')::boolean, 'the globe spawns once unlocked';
  ASSERT EXISTS (
    SELECT 1 FROM public.merge_items i
    WHERE i.generator = 'globe' AND i.level = 1
      AND i.chain = v_result -> 'item' ->> 'chain'),
    'the item belongs to the globe';

  -- 5. An unknown generator is a client bug and raises.
  v_caught := false;
  BEGIN
    PERFORM public.merge_handle_spawn_requested(v_user, pg_temp.new_event(v_user, 'spawn_requested'), '{"generator": "x"}'::jsonb);
  EXCEPTION WHEN OTHERS THEN
    v_caught := true;
  END;
  ASSERT v_caught, 'an unknown generator raises';

  -- 6. At zero energy a spawn is rejected, and the rejection is replayable.
  UPDATE public.merge_players SET energy = 0, energy_updated_at = now() WHERE user_id = v_user;
  v_event2 := gen_random_uuid();
  v_result := public.merge_emit_event('spawn_requested', '{"generator": "easel"}'::jsonb, v_event2);
  v_result := COALESCE(v_result -> 'result', v_result);
  ASSERT NOT (v_result ->> 'spawned')::boolean AND v_result ->> 'reason' = 'no_energy',
    'zero energy is rejected: ' || v_result::text;
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = 0, 'a rejection does not go below zero';
  SELECT count(*) INTO v_rows FROM public.merge_energy_ledger
  WHERE user_id = v_user AND event_id IS NOT NULL AND delta < 0 AND balance_after < 0;
  ASSERT v_rows = 0, 'the ledger never records a negative balance';

  -- 7. Regeneration follows the server clock, even with the app closed: ten
  -- intervals and a half later, the state shows ten more and keeps the rest.
  UPDATE public.merge_players
  SET energy = 5, energy_updated_at = now() - make_interval(secs => v_regen * 10 + v_regen / 2)
  WHERE user_id = v_user;
  v_state := public.merge_get_state();
  ASSERT (v_state ->> 'energy')::int = 15, 'ten intervals regenerate 10, got ' || (v_state ->> 'energy');
  SELECT energy, energy_updated_at INTO v_energy, v_at FROM public.merge_players WHERE user_id = v_user;
  ASSERT now() - v_at BETWEEN interval '0 seconds' AND make_interval(secs => v_regen),
    'the half interval is kept for the next credit';

  -- The same read again credits nothing more.
  v_state := public.merge_get_state();
  ASSERT (v_state ->> 'energy')::int = 15, 'a second read adds nothing';

  -- 8. A spawn after a long absence regenerates first, then spends.
  UPDATE public.merge_players
  SET energy = 0, energy_updated_at = now() - make_interval(secs => v_regen * 3)
  WHERE user_id = v_user;
  v_result := public.merge_handle_spawn_requested(v_user, pg_temp.new_event(v_user, 'spawn_requested'), '{"generator": "easel"}'::jsonb);
  ASSERT (v_result ->> 'spawned')::boolean, 'regenerated energy can be spent';
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = 2, 'three regenerated, one spent, got ' || v_energy;

  -- 9. Regeneration stops at the cap.
  UPDATE public.merge_players
  SET energy = v_cap - 3, energy_updated_at = now() - make_interval(secs => v_regen * 1000)
  WHERE user_id = v_user;
  v_state := public.merge_get_state();
  ASSERT (v_state ->> 'energy')::int = v_cap, 'regeneration stops at the cap';

  -- 10. Earned energy may exceed the cap, is never cut back by it, and
  -- regeneration adds nothing above it.
  UPDATE public.merge_players SET energy = v_cap, energy_updated_at = now() WHERE user_id = v_user;
  v_result := public.merge_dispatch_event(
    v_user, 'daily_challenge_completed', '{}'::jsonb, 'test:over-cap', 'trigger');
  ASSERT (v_result ->> 'granted')::int = 15, 'the daily challenge grants 15 at the cap';
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = v_cap + 15, 'earned energy goes above the cap, got ' || v_energy;
  UPDATE public.merge_players
  SET energy_updated_at = now() - make_interval(secs => v_regen * 50) WHERE user_id = v_user;
  v_state := public.merge_get_state();
  ASSERT (v_state ->> 'energy')::int = v_cap + 15, 'regeneration never reduces or adds above the cap';
  PERFORM public.merge_handle_spawn_requested(v_user, pg_temp.new_event(v_user, 'spawn_requested'), '{"generator": "easel"}'::jsonb);
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = v_cap + 14, 'a spawn above the cap spends from the total, got ' || v_energy;

  -- 11. Source rules: the daily limit holds, and a lifetime limit makes a
  -- source one-time. Both come from the config through merge_grant_energy.
  UPDATE public.merge_players SET energy = 10, energy_updated_at = now() WHERE user_id = v_user;
  v_result := public.merge_grant_energy(v_user, pg_temp.new_event(v_user, 'daily_challenge_completed'), 'daily_challenge_completed', 'learning:daily_challenge_completed');
  ASSERT (v_result ->> 'granted')::int = 0 AND v_result ->> 'reason' = 'daily_cap',
    'the daily challenge is capped at 15 per day';
  v_caught := false;
  BEGIN
    PERFORM public.merge_grant_energy(v_user, pg_temp.new_event(v_user, 'nope'), 'nope', 'x');
  EXCEPTION WHEN OTHERS THEN
    v_caught := true;
  END;
  ASSERT v_caught, 'an unknown source raises';
  ASSERT (SELECT count(*) FROM public.merge_energy_rule('card_read')) = 1, 'a known source has a rule';
  ASSERT (SELECT count(*) FROM public.merge_energy_rule('nope')) = 0, 'an unknown source has none';

  -- 12. The HUD reads merge_players over Realtime, so every handler above
  -- changed that row; the table must be published.
  ASSERT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'merge_players'),
    'merge_players is in the supabase_realtime publication';

  -- 13. An account without a player gets a clean no_player from a grant.
  v_result := public.merge_grant_energy(v_nomerge, pg_temp.new_event(v_nomerge, 'card_read'), 'card_read', 'learning:card_read');
  ASSERT (v_result ->> 'granted')::int = 0 AND v_result ->> 'reason' = 'no_player',
    'no player, no grant';

  RAISE NOTICE '06_merge_energy tests passed';
END
$test$;

ROLLBACK;
