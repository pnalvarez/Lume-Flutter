/// Stable Remote Config parameter keys used by the app.
///
/// Keep in sync with Firebase Console → Remote Config for project `lume-51a38`.
abstract final class RemoteConfigKeys {
  /// When `false`, hides the Arcade entry on Games Hub.
  ///
  /// In-app default: `true` (Arcade stays visible until the console turns it off).
  static const arcadeEnabled = 'arcade_enabled';

  /// When `false`, hides Achievements tab / unlock host / unlock toasts.
  ///
  /// In-app default: `false` (ship dark until the console turns it on).
  static const achievementsEnabled = 'achievements_enabled';

  /// Achievements list filter layout. Values: `chips`, `tabs`, `selector`.
  ///
  /// In-app default: `chips`.
  static const achievementsListFilterVariation =
      'achievements_list_filter_variation';

  /// JSON array of game slugs the app may offer, including
  /// `galeria_conhecimento`.
  ///
  /// In-app default: the published slugs. Missing or invalid JSON keeps
  /// that default.
  static const enabledGameSlugs = 'enabled_game_slugs';

  /// Master switch for Curiosity of the Day: Home list item, daily dialog,
  /// push pre-permission prompt, Profile teaser toggle and push handling.
  ///
  /// In-app default: `false` (ship dark until the console turns it on).
  static const dailyCuriosityEnabled = 'daily_curiosity_enabled';

  /// Master switch for Lume Merge. Feature tickets gate every Lume Merge
  /// surface on this flag.
  ///
  /// In-app default: `false` (ship dark until the console turns it on).
  static const lumeMergeEnabled = 'lume_merge_enabled';
}
