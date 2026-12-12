/// What granted energy, as written in the `source` parameter of
/// `merge_energy_earned`. Mirrors the sources of `merge_energy_config()` plus
/// natural regeneration (tool/seeds/merge/06_merge_energy.sql).
enum MergeEnergySource {
  regeneration('regeneration'),
  cardRead('card_read'),
  submoduleCompleted('submodule_completed'),
  minigameCompleted('minigame_completed'),
  dailyChallengeCompleted('daily_challenge_completed'),
  reviewCompleted('review_completed');

  const MergeEnergySource(this.wireValue);

  final String wireValue;
}
