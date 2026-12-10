-- Rollback for 01_merge_catalog.sql (#250). Drops the catalog and its content.
-- Run only before player state (#251) references these tables.

BEGIN;

DROP POLICY IF EXISTS "Signed-in users read merge_museum_stages" ON public.merge_museum_stages;
DROP POLICY IF EXISTS "Signed-in users read merge_orders" ON public.merge_orders;
DROP POLICY IF EXISTS "Signed-in users read merge_items" ON public.merge_items;

DROP TABLE IF EXISTS public.merge_museum_stages;
DROP TABLE IF EXISTS public.merge_orders;
DROP TABLE IF EXISTS public.merge_items;

COMMIT;
