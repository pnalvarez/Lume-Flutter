-- Rollback for 03_merge_orders.sql (#268). Removes the order functions only.
-- Player orders and coins already stored are kept. Before running it, restore
-- the 02 dispatcher, merge_emit_event and merge_get_state without the
-- order_delivered branch and the merge_issue_orders call (re-apply 02 from
-- the commit before #268), or the dispatcher will fail at runtime.

BEGIN;

DROP FUNCTION IF EXISTS public.merge_handle_order_delivered(uuid, uuid, jsonb);
DROP FUNCTION IF EXISTS public.merge_issue_orders(uuid);
DROP FUNCTION IF EXISTS public.merge_max_open_orders();

COMMIT;
