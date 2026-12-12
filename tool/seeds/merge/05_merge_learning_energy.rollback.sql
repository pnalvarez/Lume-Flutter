-- Rollback for 05_merge_learning_energy.sql (#270). Removes the four triggers
-- and the learning functions. Energy already granted and the merge_events and
-- merge_energy_ledger rows are kept. Before running it, restore the 02
-- dispatcher without the learning event branch (re-apply 02 from the commit
-- before #270), or the dispatcher will fail at runtime for those types.

BEGIN;

DROP TRIGGER IF EXISTS merge_card_read ON public.user_curiosities;
DROP TRIGGER IF EXISTS merge_match_finished ON public.game_matches;
DROP TRIGGER IF EXISTS merge_xp_event ON public.xp_events;
DROP TRIGGER IF EXISTS merge_daily_challenge ON public.user_daily_game_challenge;

DROP FUNCTION IF EXISTS public.trg_merge_daily_challenge();
DROP FUNCTION IF EXISTS public.trg_merge_xp_event();
DROP FUNCTION IF EXISTS public.trg_merge_match_finished();
DROP FUNCTION IF EXISTS public.trg_merge_card_read();
DROP FUNCTION IF EXISTS public.merge_emit_learning_event(uuid, text, text, text);
DROP FUNCTION IF EXISTS public.merge_handle_learning_event(uuid, uuid, text, jsonb);
DROP FUNCTION IF EXISTS public.merge_learning_energy_config();

COMMIT;
