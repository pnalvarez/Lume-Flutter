# Curiosity of the Day: analytics

Epic #233, ticket #242. Events are logged through `ICuriosityAnalytics`
(`lib/core/analytics/curiosity_analytics.dart`) on top of the project's
`IAnalytics` / Firebase Analytics wrapper. Callers never see event names or
parameter keys; the constants live in `AnalyticsEvents` / `AnalyticsParams`.

## Events

| Event | When | Parameters | Logged from |
| --- | --- | --- | --- |
| `push_prompt_shown` | The onboarding dialog appears | none | `HomeBloc` (`HomePushPromptShown`) |
| `push_prompt_result` | The user answers | `result`: `allowed`, `not_now`, `system_denied` | `HomeBloc` |
| `curiosity_dialog_shown` | The daily dialog appears | `curiosity_id`, `source`: `app_open` or `push` | `HomeBloc` (`HomeCuriosityDialogShown`) |
| `curiosity_dialog_dismissed` | The dialog is closed | `curiosity_id`, `seconds_open` (whole seconds) | `HomeBloc` (`HomeCuriosityDialogHandled`) |
| `curiosity_card_tapped` | The Home card is tapped | `curiosity_id` | `HomeBloc` |
| `push_received` | A teaser arrives in the foreground | `attempt`: 1 to 3 | `PushCoordinator` |
| `push_opened` | The user taps a teaser | `attempt`: 1 to 3 | `PushCoordinator` |
| `push_setting_changed` | The Settings toggle changes | `enabled`: `1` / `0` | `ProfileBloc` |

Notes:

- `enabled` is `1` / `0` because Firebase Analytics parameters are String or
  number only.
- `push_prompt_result` is `system_denied` when the user taps "Permitir" but the
  OS prompt is declined (or was already denied). It is not logged if the OS
  call throws.
- `push_setting_changed` is logged only after the server accepted the change.
- `attempt` comes from the FCM data payload (`attempt: "1".."3"`, set by the
  `curiosity-push` Edge Function from `claim_due_curiosity_pushes()`). A missing
  or out-of-range value is logged without the parameter.
- `source = push` means the dialog appeared within 60 s of a `push_opened` tap
  (one dialog per tap). Reopening from the Home card is always `app_open`.
- Pushes sent per attempt are **not** an event: read
  `daily_curiosities.pushes_sent` with SQL.
- Only taps while the app is in the background are reported
  (`FirebaseMessaging.onMessageOpenedApp`). Taps that cold-start the app are not
  handled by the app today, so they are not counted either.

## Questions they answer

| Question | How |
| --- | --- |
| Opt-in rate of the dialog | `push_prompt_result` with `result = allowed` / `push_prompt_shown` |
| Open rate per attempt (is attempt 3 worth sending?) | `push_opened` / pushes sent per attempt (SQL `pushes_sent`), grouped by `attempt`. `push_received` is a foreground-only sanity check, not the denominator |
| Share of curiosities opened from a push vs an app open | `curiosity_dialog_shown` grouped by `source` |
| Day 1 / day 7 retention of curiosity openers | Retention comparison below |
| Opt-outs after pushes | `push_setting_changed` with `enabled = 0`, compared against `push_opened` / `push_received` volume |

## Firebase console setup (one-time, manual)

Funnels and audiences cannot be created from code.

1. **Register custom definitions** (Analytics → Custom definitions) so the
   parameters are reportable: `result`, `source`, `attempt`, `seconds_open`,
   `curiosity_id`, `enabled` (event-scoped dimensions/metrics).
2. **Funnel** (Analytics → Explore → Funnel exploration):
   `push_prompt_shown` → `push_prompt_result` (`result = allowed`) →
   `curiosity_dialog_shown`. Make it open (steps not required in order across
   sessions) with a 7-day window.
3. **Audiences**: `Curiosity openers` = users who triggered
   `curiosity_dialog_shown`; `Non openers` = active users who did not.
4. **Retention comparison**: Analytics → Retention, compare the two audiences
   at day 1 and day 7.

## Verifying in DebugView

Analytics is off in debug unless forced:

```bash
flutter run --dart-define=ANALYTICS_ENABLED=true
```

Enable debug mode on the device (`adb shell setprop debug.firebase.analytics.app <package>`
on Android; `-FIRDebugEnabled` launch argument on iOS), then open
Firebase console → Analytics → DebugView and exercise each flow in the table.
