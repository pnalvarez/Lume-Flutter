-- Tests for 04_merge_museum.sql (#269). Run after 01, 02 and 04 on a dev or
-- branch database, never on production data. Everything runs in one
-- transaction that is rolled back at the end. Any failed ASSERT aborts with
-- the failing message.
--
--   psql "$DEV_DATABASE_URL" -f tool/seeds/merge/tests/04_merge_museum_test.sql

BEGIN;

DO $test$
DECLARE
  v_user uuid := gen_random_uuid();
  v_state jsonb;
  v_result jsonb;
  v_again jsonb;
  v_caught boolean;
  v_stage integer;
  v_coins integer;
  v_cost2 integer;
  v_cost3 integer;
BEGIN
  INSERT INTO auth.users (id, email) VALUES (v_user, 'merge-museum-test@example.invalid');
  PERFORM set_config('request.jwt.claim.sub', v_user::text, true);
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_user, 'role', 'authenticated')::text, true);

  SELECT coin_cost INTO v_cost2 FROM public.merge_museum_stages WHERE stage = 2;
  SELECT coin_cost INTO v_cost3 FROM public.merge_museum_stages WHERE stage = 3;

  -- 1. A new player starts at stage 1 and sees only the stage-1 unlocks.
  v_state := public.merge_get_state();
  ASSERT (v_state ->> 'museum_stage')::int = 1, 'starts at stage 1';
  ASSERT v_state -> 'unlocks' = '["generator:easel"]'::jsonb,
    'stage 1 unlocks: ' || (v_state -> 'unlocks')::text;

  -- 2. Not enough coins: rejected, nothing spent, stage unchanged.
  UPDATE public.merge_players SET coins = v_cost2 - 1 WHERE user_id = v_user;
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'stage_unlock_requested', '{"stage": 2}'::jsonb, 'k-unlock-1', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'not enough coins is rejected';
  SELECT museum_stage, coins INTO v_stage, v_coins FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_stage = 1 AND v_coins = v_cost2 - 1, 'a rejected unlock changes nothing';
  ASSERT NOT EXISTS (
    SELECT 1 FROM public.merge_events WHERE user_id = v_user AND idempotency_key = 'k-unlock-1'
  ), 'a rejected unlock leaves no event row';

  -- 3. Enough coins: spends exactly the stage cost and moves to stage 2.
  UPDATE public.merge_players SET coins = v_cost2 + 7 WHERE user_id = v_user;
  v_result := public.merge_dispatch_event(
    v_user, 'stage_unlock_requested', '{"stage": 2}'::jsonb, 'k-unlock-2', 'app');
  ASSERT (v_result ->> 'stage')::int = 2, 'result names the stage';
  ASSERT (v_result ->> 'coins_spent')::int = v_cost2, 'spends the catalog cost';
  ASSERT (v_result ->> 'coins')::int = 7, 'keeps the remainder';
  SELECT museum_stage, coins INTO v_stage, v_coins FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_stage = 2 AND v_coins = 7, 'player moved to stage 2';

  -- 4. State exposes the new content.
  v_state := public.merge_get_state();
  ASSERT (v_state ->> 'museum_stage')::int = 2, 'state shows stage 2';
  ASSERT v_state -> 'unlocks' = '["generator:easel", "generator:globe"]'::jsonb,
    'stage 2 unlocks the second generator: ' || (v_state -> 'unlocks')::text;

  -- 5. Replaying the same event id returns the first result and spends nothing.
  v_again := public.merge_dispatch_event(
    v_user, 'stage_unlock_requested', '{"stage": 2}'::jsonb, 'k-unlock-2', 'app');
  ASSERT v_again = v_result, 'replay returns the first result';
  SELECT coins INTO v_coins FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_coins = 7, 'replay does not spend twice';

  -- 6. A new event id for an unlocked stage is rejected.
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'stage_unlock_requested', '{"stage": 2}'::jsonb, 'k-unlock-3', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'an already unlocked stage is rejected';

  -- 7. Skipping a stage is rejected even with enough coins.
  UPDATE public.merge_players SET coins = 100000 WHERE user_id = v_user;
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'stage_unlock_requested', '{"stage": 4}'::jsonb, 'k-unlock-4', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'skipping a stage is rejected';

  -- 8. Each remaining transition spends its own cost (stage 3, then 4, then 5).
  v_result := public.merge_dispatch_event(
    v_user, 'stage_unlock_requested', '{"stage": 3}'::jsonb, 'k-unlock-5', 'app');
  ASSERT (v_result ->> 'coins_spent')::int = v_cost3, 'stage 3 spends its cost';
  PERFORM public.merge_dispatch_event(
    v_user, 'stage_unlock_requested', '{"stage": 4}'::jsonb, 'k-unlock-6', 'app');
  v_result := public.merge_dispatch_event(
    v_user, 'stage_unlock_requested', '{"stage": 5}'::jsonb, 'k-unlock-7', 'app');
  ASSERT (v_result ->> 'stage')::int = 5, 'reaches stage 5';
  v_state := public.merge_get_state();
  ASSERT jsonb_array_length(v_state -> 'unlocks') = 5, 'all five stages unlocked';
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'stage_unlock_requested', '{"stage": 6}'::jsonb, 'k-unlock-8', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'there is no stage 6';

  -- 9. A bad payload is rejected.
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'stage_unlock_requested', '{"stage": "two"}'::jsonb, 'k-unlock-9', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'a non-numeric stage is rejected';

  RAISE NOTICE '04_merge_museum tests passed';
END
$test$;

ROLLBACK;
