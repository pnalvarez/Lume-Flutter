/// Stable Analytics event names for Lume Merge (Firebase <= 40 chars,
/// snake_case). See docs/analytics-merge.md.
abstract final class MergeAnalyticsEvents {
  /// Fired when the Merge board screen opens.
  static const mergeOpened = 'merge_opened';

  /// Fired when a generator spawns an item on the board.
  static const mergeItemSpawned = 'merge_item_spawned';

  /// Fired when two items are merged into a higher level.
  static const mergePerformed = 'merge_performed';

  /// Fired when an order is delivered and its reward is granted.
  static const mergeOrderCompleted = 'merge_order_completed';

  /// Fired when the player tries to spawn with no energy left.
  static const mergeEnergyEmpty = 'merge_energy_empty';

  /// Fired from the server energy ledger when energy is granted. Grants
  /// happen without the app open, so the client never logs this event.
  static const mergeEnergyEarned = 'merge_energy_earned';

  /// Fired when the player leaves Merge for a trail (for example from the
  /// recharge checklist or a discovery).
  static const mergeToTrail = 'merge_to_trail';

  /// Fired when the player leaves Merge for a minigame.
  static const mergeToGame = 'merge_to_game';

  /// Fired when the player opens the details of a discovered item.
  static const mergeDiscoveryOpened = 'merge_discovery_opened';
}
