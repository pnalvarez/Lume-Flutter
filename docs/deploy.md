# Deploy setup (GitHub Actions)

Deploys **Lume** to:

- **Android** → [Firebase App Distribution](https://firebase.google.com/docs/app-distribution)
- **iOS** → [TestFlight](https://developer.apple.com/testflight/) and [Firebase App Distribution](https://firebase.google.com/docs/app-distribution) (ad hoc IPA)
- **TestFlight external testers** → every iOS and macOS TestFlight build is added to the external beta group and submitted for Beta App Review (on by default)
- **iOS App Store RC** → App Store Connect version (attach uploaded build; manual submit)
- **macOS** → [TestFlight](https://developer.apple.com/testflight/) (same App Store Connect app / bundle ID)
- **Web** → [Vercel](https://vercel.com) (`flutter build web` → production deploy)
- **Widgetbook** → a second Vercel project (design / screen catalog)

Workflow file: `.github/workflows/deploy.yml`

Ensure `android/app/google-services.json` is committed — the Android release build requires it.

## Triggers

| Trigger | Behavior |
|---------|----------|
| Push tag `v*` (e.g. `v1.0.1`) | Deploy Android + iOS + macOS + Web + Widgetbook |
| Manual **workflow_dispatch** | Toggle Android / iOS / **iOS App Store RC** / macOS / Web / **Widgetbook** / **TestFlight external testers** (macOS and RC default off; Widgetbook and external testers default on) |

Actions run titles use `run-name`, e.g. `Deploy v1.0.1 (android, ios, macos, web)` on a tag, or `Deploy manual (android, ios)` when only those platforms are selected.

Recommended release flow:

1. Merge to `main` (CI must pass)
2. Bump marketing version in `pubspec.yaml` when needed (`bump-version` skill or manual edit)
3. Commit, tag, and push:

```bash
git tag v1.0.1
git push origin main --tags
```

### TestFlight external testers

After each iOS or macOS TestFlight upload, `tool/ci/testflight_external.py` runs in its own job (**iOS → TestFlight external testers**, **macOS → TestFlight external testers**). It waits for App Store Connect to process the build, adds it to the external group, turns on tester notifications and submits the build for Beta App Review when Apple still needs to review it. Apple reviews the first build of each marketing version; later builds of an approved version reach testers without a review.

- Tag pushes always do this. Manual runs do it unless you turn off **Share the TestFlight builds with external testers**.
- The group name is `External` by default. To use another name (or several, comma-separated), set the repository variable `TESTFLIGHT_EXTERNAL_GROUPS` (Settings → Secrets and variables → Actions → Variables). If the group does not exist, the job creates it; add testers or a public link in [App Store Connect](https://appstoreconnect.apple.com) → TestFlight → External Testing.
- The job is separate from the upload, so a failure here (for example Beta App Review rejecting the build) does not undo the TestFlight upload.
- Uses the existing `APP_STORE_CONNECT_*` secrets; the API key needs **App Manager** or **Admin**.

The job never declares export compliance. The app declares it in `ios/Runner/Info.plist` and `macos/Runner/Info.plist` (`ITSAppUsesNonExemptEncryption`), and the job fails with a clear message if App Store Connect still shows the build without an answer.

The job fails (instead of finishing green) when the build ends in a state it does not recognise, for example `PROCESSING_EXCEPTION`, `BETA_REJECTED` or `EXPIRED`. It waits up to 10 minutes for `PROCESSING` to clear. Re-running it is safe: a build that is already in the group or already submitted is accepted, and a conflict is only tolerated after the job has checked the build's real state.

The script has unit tests (`tool/ci/test_testflight_external.py`, the **CI scripts** job). Run them locally with `pip install -r tool/ci/requirements.txt` and `python3 -m unittest discover -s tool/ci -p 'test_*.py'`.

One-time setup in App Store Connect → TestFlight → **Test Information**: fill in the beta app description, feedback email, contact details and, if the app needs a sign-in, the review account. Without them Apple rejects the Beta App Review submission and the job fails with that message.

### App Store release candidate (manual)

When you want a build attached to the iOS **App Store** version (not only TestFlight):

1. Bump / confirm the marketing version in `pubspec.yaml` (e.g. `1.0.1`)
2. Actions → **Deploy** → **Run workflow**
3. Enable **iOS → App Store version (upload + attach build as RC)** (optionally leave other platforms off)
4. Wait for **iOS → TestFlight** then **iOS → App Store RC** (RC polls until Apple finishes processing the build, up to ~45 minutes)
5. Open [App Store Connect](https://appstoreconnect.apple.com), finish metadata/screenshots if needed, then **Submit for Review**

The RC job creates the App Store version for the pubspec marketing version when missing, attaches the just-uploaded build, and sets export compliance (`usesNonExemptEncryption=false`) when unset. It does **not** submit for App Review.

If version `X.Y.Z` already exists in a non-editable state (e.g. Waiting for Review / Ready for Sale), bump the marketing version first.

iOS and macOS **build numbers** (`CFBundleVersion`) are set automatically in CI and **reset for each marketing version** in `pubspec.yaml`. The workflow scans App Store Connect builds for that version only (shared across iOS + macOS), then uses **max + 1**, or **1** when the version has no builds yet. Example: the first TestFlight of `1.2.3` is build `1`; the other platform, or a later upload of the same version, is `2`, then `3`. If both jobs pick the same number before the first upload is visible, CI rebuilds and retries up to two more times with the next numbers. You do not need to bump the `+N` suffix in `pubspec.yaml` for TestFlight uploads.

## GitHub secrets

Add these in **Repository → Settings → Secrets and variables → Actions**.

### Android signing

| Secret | Description |
|--------|-------------|
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded release `.jks` / `.keystore` file |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Key alias (e.g. `upload`) |
| `ANDROID_KEY_PASSWORD` | Key password |

Generate base64 locally:

```bash
base64 -i upload-keystore.jks | pbcopy
```

Create a keystore if you don't have one:

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

For local release builds, copy `android/key.properties.example` to `android/key.properties` and place the keystore at `android/app/upload-keystore.jks`.

### Firebase App Distribution

| Secret | Description |
|--------|-------------|
| `FIREBASE_TOKEN` | CI token from `firebase login:ci` |

Enable **App Distribution** in the [Firebase console](https://console.firebase.google.com/project/lume-51a38/appdistribution) and create a tester group named `internal` (or change `FIREBASE_TESTER_GROUPS` in the workflow). The same `FIREBASE_TOKEN` is used for Android and iOS. iOS goes to the `internal` group; Android goes to `internal` and `lume-users` (`FIREBASE_ANDROID_TESTER_GROUPS`). Firebase takes the group **alias**, so use the group named **Lume Users** and check that its alias is `lume-users` (shown in the group's settings), or change the variable.

CI uploads a release **APK** (not AAB) so Firebase works without linking a Google Play Developer account. Switch to AAB only when you publish on Play Store and link Firebase to Play.

| Platform | Firebase app ID | Binary |
|----------|-----------------|--------|
| Android | `1:145151164143:android:2d2d7ec6d6ad0e73ca251a` | Release APK |
| iOS | `1:145151164143:ios:879a519584454d1eca251a` | Ad hoc IPA (re-signed from the TestFlight archive) |

iOS testers install that ad hoc build from the Firebase tester page. The App Store IPA uploaded to TestFlight cannot be installed from App Distribution. Each tester device UDID must be in the ad hoc provisioning profile (`IOS_ADHOC_PROVISIONING_PROFILE_BASE64`). When a new tester registers, export their UDID from the [App Distribution testers page](https://console.firebase.google.com/project/lume-51a38/appdistribution), add the device in the Apple Developer portal, regenerate the ad hoc profile, and update the secret.

### Firebase Crashlytics

Crash reporting is wired in `lib/core/observability/` and installed from `bootstrap.dart`.

Firebase project: **`lume-51a38`**

| Platform | Firebase app | Config | Crashlytics |
|----------|--------------|--------|-------------|
| Android | `1:145151164143:android:2d2d7ec6d6ad0e73ca251a` | `android/app/google-services.json` | Yes |
| iOS | `1:145151164143:ios:879a519584454d1eca251a` | `ios/Runner/GoogleService-Info.plist` | Yes |
| macOS | Same Apple app / bundle `com.lume.learning.app` | `macos/Runner/GoogleService-Info.plist` (same plist as iOS) | Yes |
| Web | `1:145151164143:web:b41d7e35fe2d9c0fca251a` | `secrets.json` (`secrets.example.json`) | **No** — Crashlytics has no web SDK |
| Windows / Linux | — | — | **No** |

**Enable Crashlytics in the console** (one-time): open [Crashlytics for lume-51a38](https://console.firebase.google.com/project/lume-51a38/crashlytics), select the Android and iOS/macOS apps, and finish the onboarding if prompted. The dashboard populates after the first crash/report from a build with collection enabled.

Collection behavior:

- **Release / profile:** collection **on**
- **Debug:** collection **off** (keeps local runs quiet)
- Force on for a validation build: `--dart-define=CRASHLYTICS_ENABLED=true`

Validate a report (iOS / Android / macOS, collection enabled):

```bash
flutter run -d <device> --release --dart-define=CRASHLYTICS_ENABLED=true
# Temporarily call getIt<ICrashReporter>().forceCrash() once, restart the app so
# the report uploads, then check Crashlytics within a few minutes.
```

App version / build number come from native store metadata — do not put PII in custom Crashlytics keys.

**Web note:** Copy `secrets.example.json` to `secrets.json` (gitignored) and run with `--dart-define-from-file=secrets.json`. The IDE launch configs already pass that file. `DefaultFirebaseOptions.web` only reads those defines. Crashlytics still has no web SDK. For web crash/error reporting, use a web-capable tool (e.g. Sentry) in a follow-up.

### Firebase Remote Config

Feature toggles and remote parameters are wired in `lib/core/remote_config/` and installed from `bootstrap.dart` (after Crashlytics / Firebase init).

Firebase project: **`lume-51a38`**

| Platform | Remote Config |
|----------|---------------|
| iOS / Android / macOS / Web | Yes (`firebase_remote_config`) |
| Windows / Linux | **No** — in-app defaults + optional debug overrides only |

**Enable Remote Config in the console** (one-time): open [Remote Config for lume-51a38](https://console.firebase.google.com/project/lume-51a38/config), add parameters, and publish.

Known parameter keys (`RemoteConfigKeys`):

| Key | Type | In-app default | Effect |
|-----|------|----------------|--------|
| `arcade_enabled` | Boolean | `true` | Shows / hides the Arcade CTA on Games Hub |
| `achievements_enabled` | Boolean | `false` | Shows / hides Achievements tab, unlock host, and unlock toasts |
| `lume_merge_enabled` | Boolean | `false` | Master switch for Lume Merge (ship dark; feature surfaces gate on it) |
| `enabled_game_slugs` | JSON array of strings | published slugs (below) | Games Hub tiles and Arcade rounds use only these slugs |

Behavior:

- Fetch on launch (`fetchAndActivate`); fetch failures keep defaults / last activated values. A macOS debug/profile run is unsandboxed so Firebase can store its installations token; a sandboxed ad-hoc build fails that write (`SecItemAdd -34018`) and Arcade keeps the ten-slug default.
- Games Hub load, a hub tile tap, and each Arcade round refresh Remote Config first, then keep only slugs in `enabled_game_slugs`
- Debug: minimum fetch interval is `0`; release uses 1 hour
- QA without console:
  - `--dart-define=REMOTE_CONFIG_ARCADE_ENABLED=false` (or `true`)
  - `--dart-define=REMOTE_CONFIG_ACHIEVEMENTS_ENABLED=true` (or `false`)
  - `--dart-define=REMOTE_CONFIG_LUME_MERGE_ENABLED=true` (or `false`)
- `enabled_game_slugs` default (missing or invalid JSON keeps this set; `[]` is an empty set): `quiz_relampago`, `verdade_ou_mito`, `batalha_curiosidades`, `quem_sou_eu`, `leilao_dicas`, `linha_do_tempo`, `o_que_aconteceu_depois`, `conexoes_lume`, `palavra_misteriosa`, `completar_frase`, `galeria_conhecimento`, `rostos_historia`, `giro_pelo_mundo`. To enable Rostos da História on published builds, the Firebase Console `enabled_game_slugs` value must also include `rostos_historia` (the console value wins over the in-app default once fetched) and `get_hub_games` must return its catalog row.
- Debug overrides: `getIt<IRemoteConfig>().setDebugOverride('arcade_enabled', false)`, `setDebugOverride('achievements_enabled', true)`, `setDebugOverride('lume_merge_enabled', true)`, or `setDebugOverride('enabled_game_slugs', '["quiz_relampago"]')` (a `Set<String>` or `List<String>` also works). Honored in debug builds, or with `--dart-define=REMOTE_CONFIG_DEBUG_OVERRIDES=true`

Do not put PII or secrets in Remote Config values.

### Firebase Analytics + A/B Testing

Analytics is wired in `lib/core/analytics/` and installed from `bootstrap.dart` **after** Crashlytics (Firebase init) and **before** Remote Config.

| Platform | Analytics |
|----------|-----------|
| iOS / Android / macOS | Yes (`firebase_analytics`) |
| Web / Windows / Linux | **No** (NoOp) — A/B enrollment is mobile-first |

Collection behavior (same pattern as Crashlytics):

- **Release / profile:** collection **on**
- **Debug:** collection **off**
- Force on: `--dart-define=ANALYTICS_ENABLED=true`

Custom events used as A/B goals and funnel metrics (`AnalyticsEvents`):

| Event | When |
|-------|------|
| `arcade_cta_impression` | Games Hub loads with Arcade visible |
| `arcade_opened` | User taps Arcade |
| `arcade_abandoned` | User leaves arcade mid-run (includes `score`) |
| `login_submitted` / `login_succeeded` / `login_failed` | Auth submit outcomes |
| `onboarding_personal_info_completed` | Onboarding personal info saved |
| `onboarding_category_selected` | Onboarding categories saved |
| `submodule_session_started` / `completed` / `abandoned` | Trail submodule session |
| `game_round_started` / `game_session_completed` / `game_session_abandoned` | Games play sequence |
| `knowledge_gallery_round_started` / `knowledge_gallery_session_completed` / `knowledge_gallery_session_abandoned` | Visual-choice match (Galeria do Conhecimento config; includes `is_arcade`) |
| `knowledge_gallery_question_answered` | Visual-choice question graded (`question_type`, `is_correct`, `round_index`, `is_arcade`) |
| `knowledge_gallery_image_failed` | Artwork image failed to load (no URL; includes `is_arcade`) |
| `faces_of_history_round_started` / `faces_of_history_session_completed` / `faces_of_history_session_abandoned` | Visual-choice match (Rostos da História config; includes `is_arcade`) |
| `faces_of_history_question_answered` | Visual-choice question graded (`question_type`, `is_correct`, `round_index`, `is_arcade`) |
| `faces_of_history_image_failed` | Artwork image failed to load (no URL; includes `is_arcade`) |
| `giro_pelo_mundo_round_started` / `giro_pelo_mundo_session_completed` / `giro_pelo_mundo_session_abandoned` | Visual-choice match (Giro pelo Mundo config; includes `is_arcade`) |
| `giro_pelo_mundo_question_answered` | Visual-choice question graded (`question_type`, `is_correct`, `round_index`, `is_arcade`) |
| `giro_pelo_mundo_image_failed` | Image failed to load (no URL; includes `is_arcade`) |
| `achievements_tab_impression` | Achievements tab first becomes visible (exposure; includes `achievements_enabled`) — fired by `DashboardBloc` on mount |
| `achievements_opened` | User opens / navigates to the Achievements tab for the first time in a session (primary A/B goal; includes `achievements_enabled`) — fired before the RPC |
| `achievements_list_viewed` | Achievements list renders successfully (includes `locked_count`, `in_progress_count`, `completed_count`) |
| `achievements_filter_applied` | User toggles a status chip (on or off; includes `filter_status` (`locked`/`in_progress`/`completed`), `active_filter_count`, `visible_count`) |
| `achievements_filter_cleared` | User taps "Limpar filtros" to reset all chips (includes `previous_filter_count`) |
| `achievement_unlock_received` | Unlock payload received from Realtime host (includes `achievement_id`, `achievement_code`) |
| `achievement_unlock_shown` | Unlock snackbar shown to user (includes `achievement_id`, `achievement_code`) |

Shared parameter keys live in `AnalyticsParams` (`play_mode`, `game_type`, `trail_id`, `submodule_id`, `pair_id`, `score_pct`, `error_code`, …). No PII.

**Create the Arcade A/B experiment** (console — not available via public API):

1. Open [A/B Testing](https://console.firebase.google.com/project/lume-51a38/abtesting)
2. **Create experiment** → **Remote Config**
3. Parameter: `arcade_enabled`
4. Variants (example 50/50):
   - Control: `false`
   - Treatment: `true`
5. Primary goal: custom event `arcade_opened` (maximize unique users)
6. Optional secondary: `arcade_cta_impression`
7. Start the experiment and publish Remote Config when prompted

Until an experiment is running, `arcade_enabled` is controlled by Remote Config defaults/conditions only.

**Create the Achievements A/B experiment** (console — not available via public API):

1. Open [A/B Testing](https://console.firebase.google.com/project/lume-51a38/abtesting)
2. **Create experiment** → **Remote Config**
3. Parameter: `achievements_enabled`
4. Variants (example 50/50):
   - Control: `false`
   - Treatment: `true`
5. Primary goal: custom event `achievements_opened` (maximize unique users)
6. Optional secondary: `achievement_unlock_shown` (does enabling Achievements increase unlock celebrations?)
7. Start the experiment and publish Remote Config when prompted

Until an experiment is running, `achievements_enabled` is controlled by Remote Config defaults/conditions only.

### iOS / TestFlight

| Secret | Description |
|--------|-------------|
| `IOS_DISTRIBUTION_CERTIFICATE_P12_BASE64` | Base64-encoded **Apple Distribution** certificate exported as `.p12` |
| `IOS_DISTRIBUTION_CERTIFICATE_PASSWORD` | Password used when exporting the `.p12` |
| `IOS_PROVISIONING_PROFILE_BASE64` | Base64-encoded **App Store Connect** `.mobileprovision` for `com.lume.learning.app` |
| `IOS_ADHOC_PROVISIONING_PROFILE_BASE64` | Base64-encoded **Ad Hoc** `.mobileprovision` for `com.lume.learning.app` (Firebase App Distribution) |
| `APP_STORE_CONNECT_API_KEY_ID` | App Store Connect API key ID (10 chars) |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID from App Store Connect → Users and Access → Integrations |
| `APP_STORE_CONNECT_API_PRIVATE_KEY` | Full contents of the `.p8` API key file (include `BEGIN` / `END` lines) |

Create the API key in [App Store Connect](https://appstoreconnect.apple.com/access/integrations/api) with **App Manager** or **Admin** role.

Export the distribution certificate from Keychain Access → export as `.p12`, then:

```bash
base64 -i Certificates.p12 | pbcopy
```

Create an **App Store Connect** provisioning profile (Distribution — not Development) for App ID `com.lume.learning.app`, then:

```bash
base64 -i YourAppStore.mobileprovision | pbcopy
```

CI installs that profile and uses **manual** signing (team `L332B28T9P`) to build the IPA, then uploads with the App Store Connect API key.

Create a second profile of type **Ad Hoc** (same App ID and Apple Distribution certificate, with tester device UDIDs), then:

```bash
base64 -i YourAdHoc.mobileprovision | pbcopy   # → IOS_ADHOC_PROVISIONING_PROFILE_BASE64
```

After TestFlight upload, CI re-exports the same archive with that ad hoc profile and uploads the IPA to Firebase App Distribution for the iOS app `1:145151164143:ios:879a519584454d1eca251a`, group `internal`. No App Distribution SDK is required for that install link.

### macOS / TestFlight

Same App Store Connect app and bundle ID as iOS: `com.lume.learning.app` (macOS platform enabled on the app record).

| Secret | Description |
|--------|-------------|
| `MACOS_DISTRIBUTION_CERTIFICATE_P12_BASE64` | Base64-encoded **Apple Distribution** `.p12` |
| `MACOS_DISTRIBUTION_CERTIFICATE_PASSWORD` | Password for that `.p12` |
| `MACOS_INSTALLER_CERTIFICATE_P12_BASE64` | Base64-encoded **3rd Party Mac Developer Installer** `.p12` (must not be Distribution) |
| `MACOS_INSTALLER_CERTIFICATE_PASSWORD` | Password for the installer `.p12` |
| `MACOS_PROVISIONING_PROFILE_BASE64` | Base64-encoded **Mac App Store** `.provisionprofile` for `com.lume.learning.app` |

Reuse the existing `APP_STORE_CONNECT_*` secrets for upload and build-number lookup.

Export **two separate** `.p12` files from Keychain Access → **My Certificates** (each with its private key):

1. `Apple Distribution: … (L332B28T9P)` → `macos-distribution.p12`
2. `3rd Party Mac Developer Installer: … (L332B28T9P)` → `macos-installer.p12`

```bash
base64 -i macos-distribution.p12 | pbcopy   # → MACOS_DISTRIBUTION_CERTIFICATE_P12_BASE64
base64 -i macos-installer.p12 | pbcopy       # → MACOS_INSTALLER_CERTIFICATE_P12_BASE64
base64 -i Lume_Mac_App_Store.provisionprofile | pbcopy  # → MACOS_PROVISIONING_PROFILE_BASE64
```

Verify the installer file before uploading the secret:

```bash
openssl pkcs12 -in macos-installer.p12 -nokeys -passin pass:YOUR_PASSWORD \
  | openssl x509 -noout -subject
# subject must include "Installer"
```

CI imports **both** `.p12` files in a single custom keychain step (not two `import-codesign-certs` calls), builds with `flutter build macos --release`, packages a signed `.pkg` with `productbuild`, and uploads with `xcrun altool --type macos`.

`macos/Runner/Info.plist` must include `LSApplicationCategoryType` (currently `public.app-category.education`) or App Store Connect rejects the upload (error 90242).

Manual workflow runs leave the **macOS** checkbox off by default (macOS runners are expensive); enable it when you want a Mac TestFlight upload. Tag pushes still deploy macOS with the other platforms.

### Web / Vercel

| Secret | Description |
|--------|-------------|
| `VERCEL_TOKEN` | [Vercel → Account Settings → Tokens](https://vercel.com/account/tokens) (create a token with deploy access) |
| `VERCEL_ORG_ID` | Team / personal account ID from Project Settings → General → “Project ID” panel (`orgId` in `.vercel/project.json` after `vercel link`) |
| `VERCEL_PROJECT_ID` | Project ID from the same place (`projectId` in `.vercel/project.json`) |
| `FIREBASE_WEB_API_KEY` | Web app API key from `secrets.json` |
| `FIREBASE_WEB_APP_ID` | Web app id (`1:…:web:…`) |
| `FIREBASE_WEB_MESSAGING_SENDER_ID` | Firebase project number |
| `FIREBASE_WEB_PROJECT_ID` | Firebase project id |
| `FIREBASE_WEB_AUTH_DOMAIN` | Web auth domain |
| `FIREBASE_WEB_STORAGE_BUCKET` | Storage bucket |
| `FIREBASE_WEB_MEASUREMENT_ID` | Analytics measurement id |

One-time local setup (creates the Vercel project and prints the IDs):

```bash
npm i -g vercel
cd /path/to/lume
vercel link   # create or select the Flutter web project
cat .vercel/project.json   # copy orgId → VERCEL_ORG_ID, projectId → VERCEL_PROJECT_ID
```

Do **not** commit `.vercel/` (keep it gitignored). SPA routing is handled by `web/vercel.json` (copied into `build/web` by Flutter).

CI runs `flutter build web --release`, then `vercel deploy build/web --prod`. When the `FIREBASE_WEB_*` secrets above are set, the build writes `secrets.json` and passes `--dart-define-from-file=secrets.json`. Tag pushes always include Web; manual runs include it when the **Web** checkbox is enabled.

Optional: override Supabase at build time with repository Variables / secrets and pass `--dart-define=SUPABASE_URL=…` / `SUPABASE_ANON_KEY=…` in the workflow (defaults in `AppConfig` match production today).

### Widgetbook / Vercel

Widgetbook is deployed from the same `deploy.yml` workflow (job `deploy-widgetbook`) to its **own** Vercel project, so it never overwrites the app.

| Secret | Description |
|--------|-------------|
| `VERCEL_TOKEN`, `VERCEL_ORG_ID` | Same as Web above |
| `VERCEL_WIDGETBOOK_PROJECT_ID` | Project ID of the Widgetbook Vercel project (`vercel link` in a separate folder or with `--project`) |

Which branch is deployed:

- Every push to `main` that touches `lib/`, `packages/`, `assets/`, `web/` or `pubspec.*` → production, through `.github/workflows/widgetbook-deploy.yml` (so a merged PR updates Widgetbook by itself; a newer merge cancels a run still in progress).
- Tag push `v*` → production.
- Manual run: pick the branch in the **Run workflow** dropdown and enable **Widgetbook**. `main` deploys to production; any other branch deploys a **preview** whose URL is printed in the job summary.

CI runs `flutter build web --release -t lib/widgetbook/main.widgetbook.dart --output build/widgetbook`, then `vercel deploy build/widgetbook`. No Firebase / Supabase secrets are needed. Set the Vercel project's *Production Branch* to `main`.

### Widgetbook screenshots for a PR

`.github/workflows/widgetbook-screenshots.yml` builds the Widgetbook web app for a pull request and takes a PNG of each Widgetbook use case the PR adds or changes. It is **not a required check and never runs on its own**: start it with Actions > *Widgetbook screenshots* > *Run workflow* (give the PR number; optionally the Widgetbook paths, one per line), or add the `widgetbook-screenshots` label to the PR (remove and add it again to re-run). A push to the PR does not start it.

- By default it captures the use cases of changed files under `lib/widgetbook/use_cases` that have an explicit `path:` (the convention in `.claude/rules/widgetbook-screens.md`). Use cases without `path:` are listed as skipped, because their Widgetbook path is generated.
- It uploads the PNGs as the artifact `widgetbook-screenshots-pr<N>` (kept 14 days) and posts or updates one PR comment that links to it. GitHub has no API to embed images in a PR, so download the artifact and drag the images into the PR description or a comment. Screenshots are never committed (see `CLAUDE.md`).
- No secrets are needed. Fork PRs are refused. At most 12 paths per run.

## Cost notes

- Android and Web builds run on `ubuntu-latest` (1× GitHub Actions minutes)
- iOS and macOS builds run on `macos-latest` (10× minutes on the free tier)
- Prefer **tag-triggered** deploys to conserve macOS minutes; leave the macOS checkbox off for most manual runs
- Vercel has its own [usage limits](https://vercel.com/docs/limits) for hosting

## Troubleshooting

**Android: signing config not found** — verify `ANDROID_*` secrets and that `key.properties` paths match the workflow.

**Firebase: unauthorized** — regenerate token with `firebase login:ci` and update `FIREBASE_TOKEN`.

**Firebase: not linked to Google Play** — CI uses APK uploads to avoid this. If you switch back to AAB, link Play in Firebase → Project settings → Integrations.

**Android: keystore password was incorrect** — regenerate the keystore and update all four `ANDROID_*` secrets together.

**iOS: no signing certificate** — ensure the `.p12` contains an **Apple Distribution** cert (not Development).

**iOS: no provisioning profile / No Accounts** — use an **App Store Connect** profile (not Development), set `IOS_PROVISIONING_PROFILE_BASE64`, and confirm the profile includes your Distribution certificate.

**iOS: Firebase testers cannot install** — the Firebase upload must be the ad hoc IPA. Confirm `IOS_ADHOC_PROVISIONING_PROFILE_BASE64` is an Ad Hoc profile (not App Store) and that the tester UDID is registered on that profile.

**iOS: upload failed** — confirm the app record exists in App Store Connect for bundle ID `com.lume.learning.app`.

**macOS: profile doesn’t include signing certificate** — recreate the Mac App Store profile with **Apple Distribution** (not only Mac App Distribution) selected.

**macOS: missing LSApplicationCategoryType (90242)** — ensure `macos/Runner/Info.plist` has `LSApplicationCategoryType`.

**macOS: no installer identity / Installer missing after import** — `MACOS_INSTALLER_CERTIFICATE_P12_BASE64` is probably still an Apple Distribution export. Re-export **3rd Party Mac Developer Installer** from Keychain, confirm `openssl … -subject` contains `Installer`, then update the secret. CI imports both certs in one step and fails early if Installer is missing.

**Duplicate build number** — CI should take max + 1 among builds of the current marketing version (or 1 if that version has none), shared by iOS and macOS, then retry the next numbers. If this still fails, confirm the API key can read builds for `com.lume.learning.app`.

**App Store RC: version not editable** — bump `pubspec.yaml` marketing version, or cancel/finish the existing version in App Store Connect, then re-run with the RC checkbox.

**App Store RC: timed out waiting for VALID** — Apple is still processing the IPA; re-run only the RC path after the build shows as ready in App Store Connect, or re-run the full RC job (it uploads a new build).

**Vercel: Missing VERCEL_* secret** — add `VERCEL_TOKEN`, `VERCEL_ORG_ID`, and `VERCEL_PROJECT_ID` (see Web / Vercel above).

**Vercel: project not found / not linked** — run `vercel link` locally, then update `VERCEL_ORG_ID` / `VERCEL_PROJECT_ID` from `.vercel/project.json`.

**Web: blank page / routes 404** — confirm `web/vercel.json` is present so Flutter copies SPA rewrites into `build/web`.
