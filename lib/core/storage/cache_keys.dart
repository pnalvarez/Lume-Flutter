/// Stable cache keys for data-source payloads.
///
/// Every key starts with [prefix] so the whole user-scoped cache can be wiped
/// on sign-out without touching device-level [PrefsKeys].
abstract final class CacheKeys {
  static const prefix = 'cache:';

  static const profile = 'cache:profile';
  static const categoryPreferences = 'cache:category_preferences';
  static const trailBootstrap = 'cache:trail_bootstrap';
  static const trailProgress = 'cache:trail_progress';
  static const gameTrails = 'cache:game_trails';
  static const hubGames = 'cache:hub_games';
  static const dailyCuriosity = 'cache:daily_curiosity';
  static const mergeCatalog = 'cache:merge_catalog:v1';

  static String submoduleGames(int submoduleId) =>
      'cache:submodule_games:v3:$submoduleId';
}
