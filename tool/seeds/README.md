# Supabase content seeds

SQL applied to the shared Lume Supabase project (`Lume-Server`). These files are the source of truth for Flutter board tickets that seed content the client already consumes via RPCs.

## `rostos_historia.sql`

Seeds **Rostos da História** from `rostos_da_historia_conteudo.xlsx`:

- 50 `visual_content` rows (`game_slug = rostos_historia`, `content_type = person`)
- 100 `visual_questions` rows (`identify_person` + `identify_contribution`)
- Distractors as jsonb `{text, educational_note}`
- Idempotent (`WHERE NOT EXISTS` on slug / question_type)
- Does **not** set `games.is_active = true`

Apply in the Supabase SQL editor or via linked CLI:

```bash
supabase db query --linked -f tool/seeds/rostos_historia.sql
```

Verify:

```sql
SELECT count(*) FROM visual_content WHERE game_slug = 'rostos_historia';
-- 50
SELECT count(*) FROM visual_questions WHERE game_slug = 'rostos_historia';
-- 100
```

## `merge/` (Lume Merge catalog, #250)

`01_merge_catalog.sql` creates and seeds the read-only Lume Merge catalog (epic #247): `merge_items` (32 items: Easel with Renaissance and Impressionism, Globe with Europe and the Americas, 8 levels each), `merge_orders` (20 orders) and `merge_museum_stages` (5 stages). RLS is `SELECT` for `authenticated` only; the app cannot write. Idempotent (`ON CONFLICT DO NOTHING`), so re-applying never overwrites tuned content. Pair file: `01_merge_catalog.rollback.sql`.

- Numbers (coin costs, rewards, stage gating) are starting hypotheses, not validated balance.
- `detail_image_ref` is left `NULL`: where the detail images come from and where they are hosted is still open (#250). `trail_id` / `submodule_id` are optional links to `modulos` / `submodulos`.
- Apply only with the owner's go-ahead, then run the `-- Verify` queries at the bottom of the file. Run the Supabase advisors afterwards.

