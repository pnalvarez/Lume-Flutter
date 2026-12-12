import 'package:lume/core/remote_config/remote_config.dart';

/// Remote Config parameter keys for the Lume Merge energy tunables.
///
/// Keep in sync with Firebase Console -> Remote Config for project
/// `lume-51a38`. All values are whole numbers sent as strings. The server
/// stays authoritative (`merge_energy_config()` in
/// tool/seeds/merge/06_merge_energy.sql); these are the values the team tunes
/// and reads from one place, and the in-app defaults mirror that SQL.
abstract final class MergeRemoteConfigKeys {
  /// Energy above which regeneration stops.
  static const energyCap = 'merge_energy_cap';

  /// Seconds to regenerate one point of energy.
  static const energyRegenSeconds = 'merge_energy_regen_seconds';

  /// Energy one spawn costs.
  static const energySpawnCost = 'merge_energy_spawn_cost';

  /// Energy granted per card read.
  static const energyCardReadAmount = 'merge_energy_card_read_amount';

  /// Energy per day a player can earn from cards.
  static const energyCardReadDailyCap = 'merge_energy_card_read_daily_cap';

  /// Energy granted per finished submodule.
  static const energySubmoduleAmount = 'merge_energy_submodule_amount';

  /// Energy per day a player can earn from submodules.
  static const energySubmoduleDailyCap = 'merge_energy_submodule_daily_cap';

  /// Energy granted per finished minigame.
  static const energyMinigameAmount = 'merge_energy_minigame_amount';

  /// Energy per day a player can earn from minigames.
  static const energyMinigameDailyCap = 'merge_energy_minigame_daily_cap';

  /// Energy granted for the daily challenge.
  static const energyDailyChallengeAmount =
      'merge_energy_daily_challenge_amount';

  /// Energy granted per finished review.
  static const energyReviewAmount = 'merge_energy_review_amount';

  /// Energy per day a player can earn from reviews.
  static const energyReviewDailyCap = 'merge_energy_review_daily_cap';
}

/// In-app defaults for [MergeRemoteConfigKeys]. They mirror
/// `merge_energy_config()` and are the starting hypotheses of the epic, not
/// validated balance.
abstract final class MergeRemoteConfigDefaults {
  static const energyCap = 100;
  static const energyRegenSeconds = 120;
  static const energySpawnCost = 1;
  static const energyCardReadAmount = 2;
  static const energyCardReadDailyCap = 10;
  static const energySubmoduleAmount = 10;
  static const energySubmoduleDailyCap = 50;
  static const energyMinigameAmount = 5;
  static const energyMinigameDailyCap = 25;
  static const energyDailyChallengeAmount = 15;
  static const energyReviewAmount = 10;
  static const energyReviewDailyCap = 30;

  /// Every key with its default, ready for `setDefaults` or tests.
  static const values = <String, int>{
    MergeRemoteConfigKeys.energyCap: energyCap,
    MergeRemoteConfigKeys.energyRegenSeconds: energyRegenSeconds,
    MergeRemoteConfigKeys.energySpawnCost: energySpawnCost,
    MergeRemoteConfigKeys.energyCardReadAmount: energyCardReadAmount,
    MergeRemoteConfigKeys.energyCardReadDailyCap: energyCardReadDailyCap,
    MergeRemoteConfigKeys.energySubmoduleAmount: energySubmoduleAmount,
    MergeRemoteConfigKeys.energySubmoduleDailyCap: energySubmoduleDailyCap,
    MergeRemoteConfigKeys.energyMinigameAmount: energyMinigameAmount,
    MergeRemoteConfigKeys.energyMinigameDailyCap: energyMinigameDailyCap,
    MergeRemoteConfigKeys.energyDailyChallengeAmount:
        energyDailyChallengeAmount,
    MergeRemoteConfigKeys.energyReviewAmount: energyReviewAmount,
    MergeRemoteConfigKeys.energyReviewDailyCap: energyReviewDailyCap,
  };
}

/// Reads one Merge energy tunable.
///
/// A missing, non-numeric or negative value falls back to the key's default
/// so a bad console edit cannot break the economy numbers shown in the app.
int readMergeTunable(IRemoteConfig config, String key) {
  final fallback = MergeRemoteConfigDefaults.values[key]!;
  final raw = config.getString(key, defaultValue: '$fallback');
  final parsed = int.tryParse(raw.trim());
  return parsed == null || parsed < 0 ? fallback : parsed;
}
