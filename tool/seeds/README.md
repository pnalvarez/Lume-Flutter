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


## `merge/02_merge_player_state.sql` (Lume Merge player state and events, #251)

Creates the Lume Merge player state and the backend event pipeline (epic #247): `merge_players` (board snapshot, energy, coins, museum stage), `merge_events`, `merge_player_orders`, `merge_discoveries` and `merge_energy_ledger`. RLS is own rows with `SELECT` only; the app writes nothing directly. Pair file: `02_merge_player_state.rollback.sql`, which drops all player state.

- **Events:** `merge_dispatch_event` records the event and runs its handler in the same transaction. A repeated idempotency key (client id for app events, `trigger:<source>:<reference>` for triggers) returns the first result and never runs the handler twice. Handlers and the dispatcher are not executable by `anon` or `authenticated`.
- **RPCs for the app:** `merge_get_state` (creates the player on first use and returns energy recomputed from the server clock), `merge_emit_event` (the only app write; only `board_saved` is allowed for now) and `merge_get_catalog`.
- **`board_saved`:** stores the snapshot `{"version": 1, "cells": [63 cells]}` (each `null` or `{"chain": text, "level": 1..8}`, version and cells checked against `merge_items`, rebuilt so unknown keys are dropped) and records the items on the board as discoveries. The other handlers arrive in #267 to #270.
- **Trust:** the board comes from the client, so a modified client can mark any item as discovered. Treat discoveries as album and analytics data, not as a reward gate, until they are derived from server events.
- **Replays:** reusing an event id returns the first result; reusing it for a different event type is rejected.
- **Placeholders:** `merge_energy_cap()` (100) and `merge_energy_regen_seconds()` (300) are starting hypotheses, not validated balance; #267 owns tuning them.
- `merge_players` is added to the `supabase_realtime` publication so the app can watch its own row.
- Apply only with the owner's go-ahead (it depends on `01_merge_catalog.sql`), then run the `-- Verify` queries at the bottom of the file and the Supabase advisors.

## `merge/03_merge_orders.sql` (Lume Merge orders and coins, #268)

Adds order issuing and the `order_delivered` handler (epic #247). Apply it right after `02_merge_player_state.sql`: the dispatcher and `merge_get_state` in 02 now call its functions. Pair file: `03_merge_orders.rollback.sql`. Tests: `tests/03_merge_orders_test.sql` (run on a dev or branch database; it rolls back).

- **Issuing:** a player has up to 3 active orders (`merge_max_open_orders()`), drawn from `merge_orders` whose `min_museum_stage` is at most the player's stage, lowest stage first and then by slug. An order is issued to a player once. `merge_get_state` tops the player up on every read, so the first orders appear on first use.
- **`order_delivered`:** payload `{"order_id": uuid, "items": [{"chain", "level"}]}`, allowed from the app. The items must equal the order's required items (same multiset, any order). A valid delivery credits `coin_reward` once, marks the order delivered and issues the next one. A replay with the same event id returns the first result; delivering an order that is not active, or with the wrong items, is rejected.
- **Trust:** the items come from the client and are not checked against the board, so a modified client can deliver any active order. Coins are bounded (each order pays once, 20 orders) but are not proof of play.
- When the catalog has no eligible order left, the player has fewer than 3.

## `merge/04_merge_museum.sql` (Lume Merge museum evolution, #269)

Adds the `stage_unlock_requested` handler (epic #247). Apply it right after `03_merge_orders.sql`: the dispatcher and `merge_get_state` in 02 call its functions. Pair file: `04_merge_museum.rollback.sql`. Tests: `tests/04_merge_museum_test.sql` (run on a dev or branch database; it rolls back).

- **`stage_unlock_requested`:** payload `{"stage": 2..5}`, allowed from the app. The stage must be the one right after the player's current stage. The handler spends that stage's `coin_cost` from `merge_museum_stages` and moves the player to it. It is rejected when the stage is already unlocked, is not the next one, or the coins are not enough; a replay with the same event id returns the first result and spends nothing.
- **State:** `merge_get_state` now returns `unlocks`, every unlock key of the stages up to the player's, in stage order (for example `["generator:easel", "generator:globe"]`). The app reads it as `MergePlayerState.unlocks`. Costs and unlock keys come from the catalog, so rebalancing is a catalog update.
- Coins come from delivered orders (#268), which a client can claim, so a stage is bought only with coins the player holds, but those coins are not proof of play.

## `merge/05_merge_learning_energy.sql` (Lume Merge learning-to-energy events, #270)

Adds the learning energy grants (epic #247) as database triggers, so trails and minigames need no Merge code. Apply it right after `04_merge_museum.sql`: the dispatcher in 02 calls its handler. Pair file: `05_merge_learning_energy.rollback.sql`. Tests: `tests/05_merge_learning_energy_test.sql` (run on a dev or branch database; it rolls back).

- **Sources, confirmed on Lume-Server:** `card_read` from `user_curiosities` (`seen` becomes true), `submodule_completed` from `xp_events` (`submodule_cleared`, the first clear only), `minigame_completed` from `game_matches` (`finished_at` set) and from `xp_events` (`arcade_round`), `daily_challenge_completed` from `user_daily_game_challenge` (`completed_at` set). `review_completed` has a handler but no trigger: no table records a finished review yet.
- **Idempotency:** `trigger:<source>:<reference>` (curiosity id, `sub-<id>`, `match-<id>`, `arcade-<xp event id>`, challenge id), so a card or submodule grants once per account and repeats never grant twice.
- **Grants:** +2 card, +10 submodule, +5 minigame, +15 daily challenge, +10 review, each with a daily cap per source in `America/Sao_Paulo` (`merge_learning_energy_config()`). The caps (10, 50, 25, 15, 30) are placeholders, not validated balance; #267 owns the shared energy config and may replace the function. Earned energy may go above the cap.
- **Safety:** an account without a `merge_players` row is ignored (nothing recorded or created). A trigger failure is logged as a warning and never blocks the learning action. The app cannot emit these event types (`merge_emit_event` allows only app events).
- Apply only with the owner's go-ahead: it adds triggers to four production tables. Dry-run first, run the `-- Verify` queries and the Supabase advisors.

