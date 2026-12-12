-- Rollback for 02_merge_player_state.sql (#251). Drops all Merge player state:
-- boards, energy, coins, discoveries, orders and the event history.
-- Run only before handlers from #267-#270 and the app depend on it.

BEGIN;

DROP FUNCTION IF EXISTS public.merge_get_catalog();
DROP FUNCTION IF EXISTS public.merge_emit_event(text, jsonb, uuid);
DROP FUNCTION IF EXISTS public.merge_get_state();
DROP FUNCTION IF EXISTS public.merge_dispatch_event(uuid, text, jsonb, text, text);
DROP FUNCTION IF EXISTS public.merge_handle_board_saved(uuid, uuid, jsonb);
DROP FUNCTION IF EXISTS public.merge_recompute_energy(integer, timestamptz, timestamptz);
DROP FUNCTION IF EXISTS public.merge_ensure_player(uuid);
DROP FUNCTION IF EXISTS public.merge_energy_regen_seconds();
DROP FUNCTION IF EXISTS public.merge_energy_cap();

-- Dropping a table also removes it from the supabase_realtime publication and
-- drops its policies and indexes.
DROP TABLE IF EXISTS public.merge_energy_ledger;
DROP TABLE IF EXISTS public.merge_discoveries;
DROP TABLE IF EXISTS public.merge_player_orders;
DROP TABLE IF EXISTS public.merge_events;
DROP TABLE IF EXISTS public.merge_players;

COMMIT;
