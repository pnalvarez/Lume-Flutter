# Lume Merge: analytics

Epic #247, ticket #271. Client events are logged through `IMergeAnalytics`
(`lib/core/analytics/merge_analytics.dart`) on top of the project's
`IAnalytics` / Firebase Analytics wrapper. Callers never see event names or
parameter keys: the constants live in `MergeAnalyticsEvents`
(`merge_analytics_events.dart`) and `MergeAnalyticsParams`
(`merge_analytics_params.dart`); the energy sources and exit origins are the
enums in `merge_energy_source.dart` and `merge_exit_origin.dart`, all under
`lib/core/analytics/`. Events ship with the feature they measure, so each UI
ticket calls its method when it lands.

## Events

| Event | When | Parameters | Logged from | Status |
| --- | --- | --- | --- | --- |
| `merge_opened` | The Merge screen opens (not on retry) | none | `MergeBloc` (`MergeStarted`) | Wired |
| `merge_item_spawned` | A generator spawns an item | `generator_id`, `item_id` | board interactions bloc (#261) | Call site pending |
| `merge_performed` | Two items merge into a higher level | `item_id` (result), `level` | board interactions bloc (#261) | Call site pending |
| `merge_order_completed` | An order is delivered | `order_id`, `coins` | order delivery bloc (#263) | Call site pending |
| `merge_energy_empty` | A spawn is tried with no energy left | none | board interactions bloc (#261) | Call site pending |
| `merge_energy_earned` | Energy is granted | `source`, `amount` | server energy ledger | Server side, not in the app |
| `merge_to_trail` | The player leaves Merge for a trail | `origin`: `recharge_checklist`, `discovery`, `board` | recharge checklist (#262), discovery modal (#264) | Call site pending |
| `merge_to_game` | The player leaves Merge for a minigame | `origin`: same values | recharge checklist (#262), discovery modal (#264) | Call site pending |
| `merge_discovery_opened` | A discovered item's details open | `item_id` | discovery modal (#264) | Call site pending |

Notes:

- `merge_energy_earned` is emitted from the server ledger
  (`merge_energy_ledger`, written by `merge_grant_energy`) because grants and
  regeneration happen without the app open. `source` is one of
  `regeneration`, `card_read`, `submodule_completed`, `minigame_completed`,
  `daily_challenge_completed`, `review_completed` (`MergeEnergySource`).
  Sending it to GA4 needs the Measurement Protocol from the backend; that
  wiring is not part of the app and is tracked separately.
- `merge_opened` fires once per screen open. `MergeRetried` only reloads.
- Parameters carry catalog ids only, never user ids or free text.
- Event names stay under Firebase's 40 character limit (asserted in
  `test/core/analytics/merge_analytics_test.dart`).

## Funnel

Merge, spend energy, trail or minigame, energy earned, back to Merge.

| Step | Event |
| --- | --- |
| 1. Merge | `merge_opened` |
| 2. Spend energy | `merge_item_spawned` (an empty board shows as `merge_energy_empty`) |
| 3. Trail or minigame | `merge_to_trail` or `merge_to_game` |
| 4. Energy earned | `merge_energy_earned` (`source` is a learning source) |
| 5. Back to Merge | `merge_opened` |

Build it in Analytics -> Explore -> Funnel exploration as an open funnel with a
7-day window and steps 3a / 3b as alternatives.

## Cohorts and metrics

| Question | How |
| --- | --- |
| D1 and D7 retention of Merge players | Audience `Merge players` = users who triggered `merge_opened`; Analytics -> Retention at day 1 and day 7, compared with active users outside the audience |
| Sessions and time per session | Audience `Merge players`: `session_start` count per user and `user_engagement` time, filtered to `merge_opened` sessions |
| Merge-to-minigame conversion | Users with `merge_to_game` / users with `merge_opened`, same day |
| Merge-to-trail conversion | Users with `merge_to_trail` / users with `merge_opened`, same day |
| Orders completed | `merge_order_completed` count per user per day |
| Do learning sources bring players back | `merge_energy_earned` grouped by `source`, then `merge_opened` within 24 h |

## Remote Config tunables

Energy values live in Remote Config so the team can tune them without a
release (`lib/core/remote_config/merge_remote_config.dart`). Values are whole
numbers sent as strings; a missing, non-numeric or negative value falls back to
the default. The server remains authoritative
(`merge_energy_config()` in `tool/seeds/merge/06_merge_energy.sql`), and the
defaults mirror it, so a console change must be applied there too until the
backend reads these values. Defaults are starting hypotheses, not validated
balance.

| Key | Default |
| --- | --- |
| `merge_energy_cap` | 100 |
| `merge_energy_regen_seconds` | 120 |
| `merge_energy_spawn_cost` | 1 |
| `merge_energy_card_read_amount` / `_daily_cap` | 2 / 10 |
| `merge_energy_submodule_amount` / `_daily_cap` | 10 / 50 |
| `merge_energy_minigame_amount` / `_daily_cap` | 5 / 25 |
| `merge_energy_daily_challenge_amount` | 15 |
| `merge_energy_review_amount` / `_daily_cap` | 10 / 30 |

## Firebase console setup (one-time, manual)

Funnels and audiences cannot be created from code.

1. Register custom definitions (Analytics -> Custom definitions):
   `generator_id`, `item_id`, `level`, `order_id`, `coins`, `amount`, `source`,
   `origin`.
2. Create the funnel and the `Merge players` audience described above.
3. Add the retention comparison at day 1 and day 7.

## Verifying in DebugView

```bash
flutter run --dart-define=ANALYTICS_ENABLED=true
```

Enable debug mode on the device, open Firebase console -> Analytics ->
DebugView and exercise each flow in the table.
