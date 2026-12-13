import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// Product analytics used for funnels and Firebase A/B Testing goals.
///
/// Presentation depends on this interface only — never on
/// `firebase_analytics` directly.
abstract interface class IAnalytics {
  /// Logs a named event with optional [parameters].
  Future<void> logEvent(String name, {Map<String, Object>? parameters});

  /// Associates subsequent events with [userId] (e.g. auth uid).
  Future<void> setUserId(String? userId);
}

/// Stable Analytics event names (Firebase ≤40 chars, snake_case).
///
/// Shared parameter keys: see [AnalyticsParams].
abstract final class AnalyticsEvents {
  /// Fired when Games Hub loads with Arcade visible (exposure).
  static const arcadeCtaImpression = 'arcade_cta_impression';

  /// Fired when the user taps Arcade (primary experiment goal).
  static const arcadeOpened = 'arcade_opened';

  /// Fired when the user leaves an arcade run (shows score screen).
  static const arcadeAbandoned = 'arcade_abandoned';

  /// Fired when the user taps login/signup submit.
  static const loginSubmitted = 'login_submitted';

  /// Fired after successful auth (session established).
  static const loginSucceeded = 'login_succeeded';

  /// Fired when login/signup fails.
  static const loginFailed = 'login_failed';

  /// Fired when onboarding personal info is saved (not profile edit).
  static const onboardingPersonalInfoCompleted =
      'onboarding_personal_info_completed';

  /// Fired when onboarding categories are saved (not profile edit).
  static const onboardingCategorySelected = 'onboarding_category_selected';

  /// Fired when a submodule session starts loading.
  static const submoduleSessionStarted = 'submodule_session_started';

  /// Fired after pair scores flush successfully and stage is completed.
  static const submoduleSessionCompleted = 'submodule_session_completed';

  /// Fired when the user leaves or cancels a submodule session.
  static const submoduleSessionAbandoned = 'submodule_session_abandoned';

  /// Fired when a games play sequence starts.
  static const gameRoundStarted = 'game_round_started';

  /// Fired when a games play sequence finishes successfully.
  static const gameSessionCompleted = 'game_session_completed';

  /// Fired when the user abandons a games play sequence.
  static const gameSessionAbandoned = 'game_session_abandoned';

  // ── Visual-choice games (Galeria config; standalone hub play) ──────────
  //
  // Wire names are literals like every other event. VisualChoiceGameConfig
  // derives the same names from the slug prefix; a test asserts they match.

  /// Fired when a Galeria do Conhecimento visual-choice match starts.
  static const knowledgeGalleryRoundStarted = 'knowledge_gallery_round_started';

  /// Fired after each answered question in a Galeria visual-choice match.
  static const knowledgeGalleryQuestionAnswered =
      'knowledge_gallery_question_answered';

  /// Fired when a Galeria visual-choice match finishes successfully.
  static const knowledgeGallerySessionCompleted =
      'knowledge_gallery_session_completed';

  /// Fired when the user leaves a Galeria visual-choice match.
  static const knowledgeGallerySessionAbandoned =
      'knowledge_gallery_session_abandoned';

  /// Fired when an artwork image fails to load (no URL in params).
  static const knowledgeGalleryImageFailed = 'knowledge_gallery_image_failed';

  // ── Visual-choice games (Faces of History config) ──────────────────────

  /// Fired when a Rostos da História visual-choice match starts.
  static const facesOfHistoryRoundStarted = 'faces_of_history_round_started';

  /// Fired after each answered question in a Faces of History match.
  static const facesOfHistoryQuestionAnswered =
      'faces_of_history_question_answered';

  /// Fired when a Faces of History match finishes successfully.
  static const facesOfHistorySessionCompleted =
      'faces_of_history_session_completed';

  /// Fired when the user leaves a Faces of History match.
  static const facesOfHistorySessionAbandoned =
      'faces_of_history_session_abandoned';

  /// Fired when a Faces of History artwork image fails to load (no URL).
  static const facesOfHistoryImageFailed = 'faces_of_history_image_failed';

  // ── Visual-choice games (World Tour / Giro pelo Mundo config) ───────────

  /// Fired when a Giro pelo Mundo visual-choice match starts.
  static const worldTourRoundStarted = 'giro_pelo_mundo_round_started';

  /// Fired after each answered question in a Giro pelo Mundo match.
  static const worldTourQuestionAnswered = 'giro_pelo_mundo_question_answered';

  /// Fired when a Giro pelo Mundo match finishes successfully.
  static const worldTourSessionCompleted = 'giro_pelo_mundo_session_completed';

  /// Fired when the user leaves a Giro pelo Mundo match.
  static const worldTourSessionAbandoned = 'giro_pelo_mundo_session_abandoned';

  /// Fired when a Giro pelo Mundo image fails to load (no URL in params).
  static const worldTourImageFailed = 'giro_pelo_mundo_image_failed';

  // ── Achievements ────────────────────────────────────────────────────────

  /// Fired when the Achievements tab/route becomes visible (exposure).
  static const achievementsTabImpression = 'achievements_tab_impression';

  /// Fired when the user actively opens / navigates to the Achievements tab.
  static const achievementsOpened = 'achievements_opened';

  /// Fired when the achievements list data is rendered successfully.
  static const achievementsListViewed = 'achievements_list_viewed';

  /// Fired when the user toggles a status filter chip (on or off).
  static const achievementsFilterApplied = 'achievements_filter_applied';

  /// Fired when the user taps "Limpar filtros" to reset all filter chips.
  static const achievementsFilterCleared = 'achievements_filter_cleared';

  /// Fired when an unlock payload arrives (Realtime / host → client).
  static const achievementUnlockReceived = 'achievement_unlock_received';

  /// Fired when the unlock snackbar/toast is actually shown to the user.
  static const achievementUnlockShown = 'achievement_unlock_shown';

  // ── Curiosity of the Day (see docs/analytics-curiosity.md) ──────────────

  /// Fired when the notification pre-permission dialog appears.
  static const pushPromptShown = 'push_prompt_shown';

  /// Fired when the user answers the pre-permission dialog.
  static const pushPromptResult = 'push_prompt_result';

  /// Fired when the daily curiosity dialog appears.
  static const curiosityDialogShown = 'curiosity_dialog_shown';

  /// Fired when the daily curiosity dialog is closed.
  static const curiosityDialogDismissed = 'curiosity_dialog_dismissed';

  /// Fired when the Home curiosity card is tapped.
  static const curiosityCardTapped = 'curiosity_card_tapped';

  /// Fired when a teaser push arrives while the app is in the foreground.
  static const pushReceived = 'push_received';

  /// Fired when the user taps a teaser push.
  static const pushOpened = 'push_opened';

  /// Fired when the Settings daily teaser toggle changes.
  static const pushSettingChanged = 'push_setting_changed';

  /// Fired when the Merge new discovery modal is shown to the player.
  static const mergeDiscoveryOpened = 'merge_discovery_opened';
}

/// Shared Analytics parameter keys (no PII).
abstract final class AnalyticsParams {
  static const mode = 'mode';
  static const destination = 'destination';
  static const errorCode = 'error_code';
  static const categoryId = 'category_id';
  static const trailId = 'trail_id';
  static const submoduleId = 'submodule_id';
  static const pairId = 'pair_id';
  static const scorePct = 'score_pct';
  static const correctCount = 'correct_count';
  static const reason = 'reason';
  static const playMode = 'play_mode';
  static const gameType = 'game_type';
  static const roundsTotal = 'rounds_total';
  static const roundIndex = 'round_index';
  static const gamesPlayed = 'games_played';
  static const score = 'score';
  static const record = 'record';
  static const arcadeEnabled = 'arcade_enabled';
  static const questionType = 'question_type';
  static const itemId = 'item_id';
  static const chain = 'chain';
  static const level = 'level';

  /// `1` / `0` (Firebase Analytics params are String or num only).
  static const isCorrect = 'is_correct';

  /// `true` when a visual-choice game is played inside Arcade.
  static const isArcade = 'is_arcade';

  // ── Achievements ────────────────────────────────────────────────────────

  /// Mirror of the `achievements_enabled` Remote Config flag at event time.
  static const achievementsEnabled = 'achievements_enabled';

  /// Stable catalog achievement id (not a user id).
  static const achievementId = 'achievement_id';

  /// Catalog code, e.g. `first_submodule`.
  static const achievementCode = 'achievement_code';

  /// Achievement status: `locked` / `in_progress` / `completed`.
  static const achievementStatus = 'status';

  /// Snapshot counts on the achievements list after load.
  static const lockedCount = 'locked_count';
  static const inProgressCount = 'in_progress_count';
  static const completedCount = 'completed_count';

  /// The status chip that was toggled: `completed` / `in_progress` / `locked`.
  static const filterStatus = 'filter_status';

  /// Total number of chips selected after the toggle.
  static const activeFilterCount = 'active_filter_count';

  /// Items visible in the list after the filter is applied.
  static const visibleCount = 'visible_count';

  /// Chips that were active before a full filter clear.
  static const previousFilterCount = 'previous_filter_count';

  // ── Curiosity of the Day ────────────────────────────────────────────────

  /// `allowed` / `not_now` / `system_denied` (see [PushPromptResult]).
  static const result = 'result';

  /// Id of the daily curiosity (not a user id).
  static const curiosityId = 'curiosity_id';

  /// `app_open` / `push` (see [CuriositySource]).
  static const source = 'source';

  /// Whole seconds the curiosity dialog stayed open.
  static const secondsOpen = 'seconds_open';

  /// Which push of the day (1 to 3).
  static const attempt = 'attempt';

  /// `1` / `0`: the Settings toggle state after the change.
  static const enabled = 'enabled';
}

/// No-op client for unsupported platforms / failed install.
final class NoOpAnalytics implements IAnalytics {
  const NoOpAnalytics();

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {}

  @override
  Future<void> setUserId(String? userId) async {}
}

/// Firebase Analytics implementation (iOS / Android / macOS / web when available).
final class FirebaseAnalyticsClient implements IAnalytics {
  FirebaseAnalyticsClient({FirebaseAnalytics? analytics})
    : _analytics = analytics ?? FirebaseAnalytics.instance;

  final FirebaseAnalytics _analytics;

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) {
    return _analytics.logEvent(name: name, parameters: parameters);
  }

  @override
  Future<void> setUserId(String? userId) {
    return _analytics.setUserId(id: userId);
  }
}

/// Installs Analytics after Firebase Core init (Crashlytics).
///
/// Required for Firebase A/B Testing enrollment and experiment goal metrics.
final class AnalyticsService {
  AnalyticsService._();

  static IAnalytics client = const NoOpAnalytics();

  /// Whether this build should send Analytics events.
  ///
  /// Off in debug by default; force with `--dart-define=ANALYTICS_ENABLED=true`.
  static bool get collectionEnabled {
    const forced = bool.fromEnvironment('ANALYTICS_ENABLED');
    if (forced) return true;
    return !kDebugMode;
  }

  static bool get _isAnalyticsTarget {
    // Analytics Flutter plugin supports mobile + web; keep parity with Remote
    // Config / Crashlytics for A/B (experiments need mobile Analytics).
    return kIsWeb ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  /// Initializes Analytics when supported.
  static Future<void> install() async {
    if (!_isAnalyticsTarget) {
      client = const NoOpAnalytics();
      return;
    }

    try {
      final analytics = FirebaseAnalytics.instance;
      await analytics.setAnalyticsCollectionEnabled(collectionEnabled);
      if (!collectionEnabled) {
        client = const NoOpAnalytics();
        return;
      }
      client = FirebaseAnalyticsClient(analytics: analytics);
    } on Object catch (error, stack) {
      client = const NoOpAnalytics();
      debugPrint('Analytics install failed: $error\n$stack');
    }
  }
}
