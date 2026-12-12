-- Tests for 05_merge_learning_energy.sql (#270). Run after 01, 02 and 05 on a
-- dev or branch database that has the Lume learning tables, never on
-- production data. Everything runs in one transaction that is rolled back at
-- the end. Any failed ASSERT aborts with the failing message. The trigger
-- section needs one row in curiosities, games and daily_game_challenge and
-- skips a part with a NOTICE when its fixture is missing.
--
--   psql "$DEV_DATABASE_URL" -f tool/seeds/merge/tests/05_merge_learning_energy_test.sql

BEGIN;

DO $test$
DECLARE
  v_user uuid := gen_random_uuid();
  v_nomerge uuid := gen_random_uuid();
  v_result jsonb;
  v_again jsonb;
  v_energy integer;
  v_sum integer;
  v_caught boolean;
  v_cap integer;
  v_fixture uuid;
  v_match uuid;
  v_events integer;
  i integer;
BEGIN
  INSERT INTO auth.users (id, email) VALUES
    (v_user, 'merge-learning-test-1@example.invalid'),
    (v_nomerge, 'merge-learning-test-2@example.invalid');
  PERFORM set_config('request.jwt.claim.sub', v_user::text, true);
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_user, 'role', 'authenticated')::text, true);

  -- The player exists with 10 energy, well below the cap.
  PERFORM public.merge_get_state();
  UPDATE public.merge_players SET energy = 10, energy_updated_at = now() WHERE user_id = v_user;

  -- 1. A card read grants 2 once; replaying the key grants nothing more.
  v_result := public.merge_dispatch_event(
    v_user, 'card_read', '{"source": "card", "reference": "c1"}'::jsonb, 'trigger:card:c1', 'trigger');
  ASSERT (v_result ->> 'granted')::int = 2, 'a card read grants 2';
  v_again := public.merge_dispatch_event(
    v_user, 'card_read', '{"source": "card", "reference": "c1"}'::jsonb, 'trigger:card:c1', 'trigger');
  ASSERT v_again = v_result, 'a replay returns the first result';
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = 12, 'energy is 12 after one grant, got ' || v_energy;
  SELECT count(*) INTO v_events FROM public.merge_energy_ledger
  WHERE user_id = v_user AND reason = 'learning:card_read';
  ASSERT v_events = 1, 'one ledger row for the card read';

  -- 2. The daily cap for cards stops further grants and keeps the cap exact.
  SELECT daily_cap INTO v_cap FROM public.merge_learning_energy_config() WHERE source = 'card_read';
  FOR i IN 2..(v_cap / 2) LOOP
    PERFORM public.merge_dispatch_event(
      v_user, 'card_read', '{}'::jsonb, 'trigger:card:c' || i, 'trigger');
  END LOOP;
  v_result := public.merge_dispatch_event(
    v_user, 'card_read', '{}'::jsonb, 'trigger:card:over', 'trigger');
  ASSERT (v_result ->> 'granted')::int = 0 AND v_result ->> 'reason' = 'daily_cap',
    'over the cap grants nothing';
  SELECT sum(delta) INTO v_sum FROM public.merge_energy_ledger
  WHERE user_id = v_user AND reason = 'learning:card_read';
  ASSERT v_sum = v_cap, 'cards grant exactly the daily cap';
  -- A capped reference stays consumed.
  v_again := public.merge_dispatch_event(
    v_user, 'card_read', '{}'::jsonb, 'trigger:card:over', 'trigger');
  ASSERT v_again = v_result, 'a capped event is idempotent too';

  -- 3. Every other source grants its configured amount.
  v_result := public.merge_dispatch_event(
    v_user, 'submodule_completed', '{}'::jsonb, 'trigger:submodule:s1', 'trigger');
  ASSERT (v_result ->> 'granted')::int = 10, 'a submodule grants 10';
  v_result := public.merge_dispatch_event(
    v_user, 'minigame_completed', '{}'::jsonb, 'trigger:minigame:m1', 'trigger');
  ASSERT (v_result ->> 'granted')::int = 5, 'a minigame grants 5';
  v_result := public.merge_dispatch_event(
    v_user, 'daily_challenge_completed', '{}'::jsonb, 'trigger:daily_challenge:d1', 'trigger');
  ASSERT (v_result ->> 'granted')::int = 15, 'a daily challenge grants 15';
  v_result := public.merge_dispatch_event(
    v_user, 'review_completed', '{}'::jsonb, 'trigger:review:r1', 'trigger');
  ASSERT (v_result ->> 'granted')::int = 10, 'a review grants 10';

  -- 4. Earned energy may go above the cap.
  UPDATE public.merge_players SET energy = public.merge_energy_cap(), energy_updated_at = now()
  WHERE user_id = v_user;
  v_result := public.merge_dispatch_event(
    v_user, 'submodule_completed', '{}'::jsonb, 'trigger:submodule:s2', 'trigger');
  SELECT energy INTO v_energy FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_energy = public.merge_energy_cap() + 10, 'energy goes above the cap, got ' || v_energy;
  ASSERT (v_result ->> 'energy')::int = v_energy, 'the result reports the new energy';

  -- 5. The app cannot emit learning events.
  v_caught := false;
  BEGIN
    PERFORM public.merge_emit_event('card_read', '{}'::jsonb, gen_random_uuid());
  EXCEPTION WHEN SQLSTATE '42501' THEN v_caught := true;
  END;
  ASSERT v_caught, 'merge_emit_event rejects learning events';

  -- 6. An account without Merge state is ignored: no state, no event.
  PERFORM public.merge_emit_learning_event(v_nomerge, 'card_read', 'card', 'cx');
  ASSERT NOT EXISTS (SELECT 1 FROM public.merge_players WHERE user_id = v_nomerge),
    'no player row is created for a learning event';
  ASSERT NOT EXISTS (SELECT 1 FROM public.merge_events WHERE user_id = v_nomerge),
    'no event is recorded for an account without Merge state';

  -- 7. The helper emits through the dispatcher with the documented key.
  PERFORM public.merge_emit_learning_event(v_user, 'minigame_completed', 'minigame', 'helper-1');
  ASSERT EXISTS (
    SELECT 1 FROM public.merge_events
    WHERE user_id = v_user AND idempotency_key = 'trigger:minigame:helper-1' AND origin = 'trigger'
  ), 'helper records a trigger-origin event';
  PERFORM public.merge_emit_learning_event(v_user, 'minigame_completed', 'minigame', 'helper-1');
  SELECT count(*) INTO v_events FROM public.merge_energy_ledger
  WHERE user_id = v_user AND event_id = (
    SELECT id FROM public.merge_events
    WHERE user_id = v_user AND idempotency_key = 'trigger:minigame:helper-1');
  ASSERT v_events = 1, 'the helper is idempotent';

  -- 8. Real triggers (each part needs its fixture).
  -- Card read: user_curiosities.
  SELECT id INTO v_fixture FROM public.curiosities LIMIT 1;
  IF v_fixture IS NOT NULL THEN
    INSERT INTO public.user_curiosities (user_id, curiosity_id, seen, seen_at)
    VALUES (v_user, v_fixture, false, null);
    ASSERT NOT EXISTS (
      SELECT 1 FROM public.merge_events
      WHERE user_id = v_user AND idempotency_key = 'trigger:card:' || v_fixture::text
    ), 'an unseen curiosity is not a card read';
    UPDATE public.user_curiosities SET seen = true, seen_at = now()
    WHERE user_id = v_user AND curiosity_id = v_fixture;
    ASSERT EXISTS (
      SELECT 1 FROM public.merge_events
      WHERE user_id = v_user AND idempotency_key = 'trigger:card:' || v_fixture::text
    ), 'marking a curiosity seen emits card_read';
  ELSE
    RAISE NOTICE 'skipped: card trigger (no curiosities row)';
  END IF;

  -- Minigame: game_matches.
  SELECT id INTO v_fixture FROM public.games LIMIT 1;
  IF v_fixture IS NOT NULL THEN
    INSERT INTO public.game_matches (user_id, game_id) VALUES (v_user, v_fixture)
    RETURNING id INTO v_match;
    ASSERT NOT EXISTS (
      SELECT 1 FROM public.merge_events
      WHERE user_id = v_user AND idempotency_key = 'trigger:minigame:match-' || v_match::text
    ), 'a started match emits nothing';
    UPDATE public.game_matches SET finished_at = now() WHERE id = v_match;
    ASSERT EXISTS (
      SELECT 1 FROM public.merge_events
      WHERE user_id = v_user AND idempotency_key = 'trigger:minigame:match-' || v_match::text
    ), 'finishing a match emits minigame_completed';
  ELSE
    RAISE NOTICE 'skipped: match trigger (no games row)';
  END IF;

  -- Submodule and arcade: xp_events.
  INSERT INTO public.xp_events (user_id, event_type, source_id, xp_amount)
  VALUES (v_user, 'submodule_cleared', 'sub-test-1', 60);
  ASSERT EXISTS (
    SELECT 1 FROM public.merge_events
    WHERE user_id = v_user AND idempotency_key = 'trigger:submodule:sub-test-1'
  ), 'a first clear emits submodule_completed';
  INSERT INTO public.xp_events (user_id, event_type, source_id, xp_amount)
  VALUES (v_user, 'submodule_replay', 'sub-replay-test-1-20260101', 10);
  ASSERT NOT EXISTS (
    SELECT 1 FROM public.merge_events
    WHERE user_id = v_user AND idempotency_key LIKE 'trigger:submodule:sub-replay%'
  ), 'a replay does not emit';
  INSERT INTO public.xp_events (user_id, event_type, source_id, xp_amount)
  VALUES (v_user, 'arcade_round', null, 3);
  ASSERT EXISTS (
    SELECT 1 FROM public.merge_events
    WHERE user_id = v_user AND idempotency_key LIKE 'trigger:minigame:arcade-%'
  ), 'an arcade round emits minigame_completed';

  -- Accounts without Merge state: the same learning rows change nothing.
  INSERT INTO public.xp_events (user_id, event_type, source_id, xp_amount)
  VALUES (v_nomerge, 'submodule_cleared', 'sub-test-2', 60);
  ASSERT NOT EXISTS (SELECT 1 FROM public.merge_events WHERE user_id = v_nomerge),
    'a learning row of a non-Merge account emits nothing';

  -- Daily challenge.
  SELECT id INTO v_fixture FROM public.daily_game_challenge LIMIT 1;
  IF v_fixture IS NOT NULL THEN
    INSERT INTO public.user_daily_game_challenge (user_id, daily_game_challenge_id, completed_at)
    VALUES (v_user, v_fixture, now());
    ASSERT EXISTS (
      SELECT 1 FROM public.merge_events
      WHERE user_id = v_user AND idempotency_key = 'trigger:daily_challenge:' || v_fixture::text
    ), 'completing the daily challenge emits daily_challenge_completed';
  ELSE
    RAISE NOTICE 'skipped: daily challenge trigger (no daily_game_challenge row)';
  END IF;

  RAISE NOTICE '05_merge_learning_energy tests passed';
END
$test$;

ROLLBACK;
