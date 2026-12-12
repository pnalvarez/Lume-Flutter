/// Stable cache keys for data-source payloads.
abstract final class CacheKeys {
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
