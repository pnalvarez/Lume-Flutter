/// Local preference keys that are not API cache payloads.
abstract final class PrefsKeys {
  static const onboardingSeen = 'prefs:onboarding_seen';

  /// Set once the Home pre-permission dialog for the daily teaser was answered.
  static const pushPromptShown = 'prefs:push_prompt_shown';
}
