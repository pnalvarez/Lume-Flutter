-- Tests for 03_merge_orders.sql (#268). Run after 01, 02 and 03 on a dev or
-- branch database, never on production data. Everything runs in one
-- transaction that is rolled back at the end. Any failed ASSERT aborts with
-- the failing message.
--
--   psql "$DEV_DATABASE_URL" -f tool/seeds/merge/tests/03_merge_orders_test.sql

BEGIN;

DO $test$
DECLARE
  v_user uuid := gen_random_uuid();
  v_other uuid := gen_random_uuid();
  v_state jsonb;
  v_result jsonb;
  v_result_again jsonb;
  v_order uuid;
  v_slugs text[];
  v_coins integer;
  v_caught boolean;
BEGIN
  INSERT INTO auth.users (id, email) VALUES
    (v_user, 'merge-orders-test-1@example.invalid'),
    (v_other, 'merge-orders-test-2@example.invalid');

  PERFORM set_config('request.jwt.claim.sub', v_user::text, true);
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_user, 'role', 'authenticated')::text, true);

  -- 1. First read creates the player and issues 3 stage-1 orders, in order.
  v_state := public.merge_get_state();
  ASSERT jsonb_array_length(v_state -> 'orders') = 3, 'first read issues 3 orders';
  SELECT array_agg(o.slug ORDER BY o.slug) INTO v_slugs
  FROM public.merge_player_orders po JOIN public.merge_orders o ON o.id = po.order_id
  WHERE po.user_id = v_user AND po.status = 'active';
  ASSERT v_slugs = ARRAY['order-01', 'order-02', 'order-03'], 'lowest slugs first: ' || v_slugs::text;

  -- 2. A second read changes nothing.
  v_state := public.merge_get_state();
  ASSERT jsonb_array_length(v_state -> 'orders') = 3, 'second read keeps 3 orders';

  -- 3. Valid delivery of order-01 (renaissance level 2): coins once, next order.
  SELECT id INTO v_order FROM public.merge_orders WHERE slug = 'order-01';
  v_result := public.merge_dispatch_event(
    v_user, 'order_delivered',
    jsonb_build_object('order_id', v_order,
                       'items', '[{"chain": "renaissance", "level": 2}]'::jsonb),
    'k-deliver-1', 'app');
  ASSERT (v_result ->> 'coins_awarded')::int = 10, 'order-01 pays 10';
  ASSERT (v_result ->> 'coins')::int = 10, 'coins are credited';
  ASSERT jsonb_array_length(v_result -> 'new_order_ids') = 1, 'one next order issued';
  SELECT count(*) INTO v_coins FROM public.merge_player_orders
  WHERE user_id = v_user AND status = 'active';
  ASSERT v_coins = 3, 'still 3 active orders';
  ASSERT EXISTS (
    SELECT 1 FROM public.merge_player_orders po
    JOIN public.merge_orders o ON o.id = po.order_id
    WHERE po.user_id = v_user AND o.slug = 'order-04' AND po.status = 'active'
  ), 'order-04 is the next order';

  -- 4. Replaying the same event id returns the first result, no second payout.
  v_result_again := public.merge_dispatch_event(
    v_user, 'order_delivered',
    jsonb_build_object('order_id', v_order,
                       'items', '[{"chain": "renaissance", "level": 2}]'::jsonb),
    'k-deliver-1', 'app');
  ASSERT v_result_again = v_result, 'replay returns the first result';
  SELECT coins INTO v_coins FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_coins = 10, 'replay does not pay twice';

  -- 5. A new event id for an order that is already delivered is rejected.
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'order_delivered',
      jsonb_build_object('order_id', v_order,
                         'items', '[{"chain": "renaissance", "level": 2}]'::jsonb),
      'k-deliver-1b', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'delivered order cannot be delivered again';

  -- 6. Wrong items are rejected and pay nothing (order-02 needs renaissance 3).
  SELECT id INTO v_order FROM public.merge_orders WHERE slug = 'order-02';
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'order_delivered',
      jsonb_build_object('order_id', v_order,
                         'items', '[{"chain": "renaissance", "level": 2}]'::jsonb),
      'k-deliver-2', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'wrong items are rejected';
  SELECT coins INTO v_coins FROM public.merge_players WHERE user_id = v_user;
  ASSERT v_coins = 10, 'a rejected delivery pays nothing';
  ASSERT NOT EXISTS (
    SELECT 1 FROM public.merge_events WHERE user_id = v_user AND idempotency_key = 'k-deliver-2'
  ), 'a rejected delivery leaves no event row';

  -- 7. Missing items (a subset of a two-item order) are rejected.
  SELECT id INTO v_order FROM public.merge_orders WHERE slug = 'order-06';
  INSERT INTO public.merge_player_orders (user_id, order_id) VALUES (v_user, v_order);
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'order_delivered',
      jsonb_build_object('order_id', v_order,
                         'items', '[{"chain": "renaissance", "level": 2}]'::jsonb),
      'k-deliver-3', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'a subset of the items is rejected';

  -- 8. Item order does not matter (order-06 needs renaissance 2 and 3).
  v_result := public.merge_dispatch_event(
    v_user, 'order_delivered',
    jsonb_build_object('order_id', v_order,
                       'items', '[{"chain": "renaissance", "level": 3},
                                  {"chain": "renaissance", "level": 2}]'::jsonb),
    'k-deliver-4', 'app');
  ASSERT (v_result ->> 'coins_awarded')::int = 30, 'order-06 pays 30';

  -- 9. An order that was never issued to the player is rejected.
  SELECT id INTO v_order FROM public.merge_orders WHERE slug = 'order-20';
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'order_delivered',
      jsonb_build_object('order_id', v_order, 'items', '[{"chain": "x", "level": 1}]'::jsonb),
      'k-deliver-5', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'an order that is not active is rejected';

  -- 10. A bad payload is rejected.
  v_caught := false;
  BEGIN
    PERFORM public.merge_dispatch_event(
      v_user, 'order_delivered', '{"items": []}'::jsonb, 'k-deliver-6', 'app');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_caught := true;
  END;
  ASSERT v_caught, 'a payload without order_id is rejected';

  -- 11. Stage gating: with stage 1 and every stage-1 order delivered, nothing new
  --     is issued; at stage 2 the stage-2 orders start (order-07 first).
  UPDATE public.merge_player_orders po SET status = 'delivered', delivered_at = now()
  WHERE po.user_id = v_user AND po.status = 'active';
  INSERT INTO public.merge_player_orders (user_id, order_id, status, delivered_at)
  SELECT v_user, o.id, 'delivered', now()
  FROM public.merge_orders o
  WHERE o.min_museum_stage = 1
    AND NOT EXISTS (SELECT 1 FROM public.merge_player_orders x
                    WHERE x.user_id = v_user AND x.order_id = o.id);
  ASSERT cardinality(public.merge_issue_orders(v_user)) = 0, 'no stage-2 order at stage 1';
  UPDATE public.merge_players SET museum_stage = 2 WHERE user_id = v_user;
  ASSERT cardinality(public.merge_issue_orders(v_user)) = 3, 'stage 2 opens 3 orders';
  SELECT array_agg(o.slug ORDER BY o.slug) INTO v_slugs
  FROM public.merge_player_orders po JOIN public.merge_orders o ON o.id = po.order_id
  WHERE po.user_id = v_user AND po.status = 'active';
  ASSERT v_slugs = ARRAY['order-07', 'order-08', 'order-09'], 'stage 2 orders: ' || v_slugs::text;

  -- 12. Another player is independent.
  PERFORM set_config('request.jwt.claim.sub', v_other::text, true);
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', v_other, 'role', 'authenticated')::text, true);
  v_state := public.merge_get_state();
  ASSERT jsonb_array_length(v_state -> 'orders') = 3, 'another player gets their own 3 orders';
  ASSERT (v_state ->> 'coins')::int = 0, 'another player starts with 0 coins';

  RAISE NOTICE '03_merge_orders tests passed';
END
$test$;

ROLLBACK;
