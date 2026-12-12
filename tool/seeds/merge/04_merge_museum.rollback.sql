-- Rollback for 04_merge_museum.sql (#269). Removes the museum functions only;
-- player stages and coins already stored are kept. Before running it, restore
-- the 02 dispatcher, merge_emit_event and merge_get_state without the
-- stage_unlock_requested branch and the "unlocks" key (re-apply 02 from the
-- commit before #269), or they will fail at runtime.

BEGIN;

DROP FUNCTION IF EXISTS public.merge_unlocked_keys(smallint);
DROP FUNCTION IF EXISTS public.merge_handle_stage_unlock_requested(uuid, uuid, jsonb);

COMMIT;
