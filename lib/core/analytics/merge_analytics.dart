import 'package:injectable/injectable.dart';
import 'package:lume/core/analytics/analytics.dart';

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

/// Parameter keys carried by the Merge events (no PII).
abstract final class MergeAnalyticsParams {
  /// Catalog id of the generator that spawned an item.
  static const generatorId = 'generator_id';

  /// Catalog id of an item (spawned, produced by a merge, or discovered).
  static const itemId = 'item_id';

  /// Level of the item a merge produced.
  static const level = 'level';

  /// Catalog id of a delivered order.
  static const orderId = 'order_id';

  /// Coins granted by an order.
  static const coins = 'coins';

  /// Energy granted by one ledger entry.
  static const amount = 'amount';

  /// What granted the energy (see [MergeEnergySource]).
  static const source = AnalyticsParams.source;

  /// Where the player left Merge from (see [MergeExitOrigin]).
  static const origin = 'origin';
}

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

/// The Merge surface a `merge_to_trail` / `merge_to_game` exit started from.
enum MergeExitOrigin {
  rechargeChecklist('recharge_checklist'),
  discovery('discovery'),
  board('board');

  const MergeExitOrigin(this.wireValue);

  final String wireValue;
}

/// Typed logging for the Lume Merge funnel.
///
/// Callers never touch event names or parameter keys: this interface is the
/// single place that defines what each event carries. `merge_energy_earned`
/// has no method here because the server ledger emits it.
abstract interface class IMergeAnalytics {
  void mergeOpened();

  void itemSpawned({required String generatorId, required String itemId});

  void mergePerformed({required String itemId, required int level});

  void orderCompleted({required String orderId, required int coins});

  void energyEmpty();

  void mergeToTrail({required MergeExitOrigin origin});

  void mergeToGame({required MergeExitOrigin origin});

  void discoveryOpened({required String itemId});
}

@LazySingleton(as: IMergeAnalytics)
final class MergeAnalytics implements IMergeAnalytics {
  MergeAnalytics(this._analytics);

  final IAnalytics _analytics;

  @override
  void mergeOpened() => _log(MergeAnalyticsEvents.mergeOpened);

  @override
  void itemSpawned({required String generatorId, required String itemId}) =>
      _log(MergeAnalyticsEvents.mergeItemSpawned, {
        MergeAnalyticsParams.generatorId: generatorId,
        MergeAnalyticsParams.itemId: itemId,
      });

  @override
  void mergePerformed({required String itemId, required int level}) =>
      _log(MergeAnalyticsEvents.mergePerformed, {
        MergeAnalyticsParams.itemId: itemId,
        MergeAnalyticsParams.level: level,
      });

  @override
  void orderCompleted({required String orderId, required int coins}) =>
      _log(MergeAnalyticsEvents.mergeOrderCompleted, {
        MergeAnalyticsParams.orderId: orderId,
        MergeAnalyticsParams.coins: coins,
      });

  @override
  void energyEmpty() => _log(MergeAnalyticsEvents.mergeEnergyEmpty);

  @override
  void mergeToTrail({required MergeExitOrigin origin}) => _log(
    MergeAnalyticsEvents.mergeToTrail,
    {MergeAnalyticsParams.origin: origin.wireValue},
  );

  @override
  void mergeToGame({required MergeExitOrigin origin}) => _log(
    MergeAnalyticsEvents.mergeToGame,
    {MergeAnalyticsParams.origin: origin.wireValue},
  );

  @override
  void discoveryOpened({required String itemId}) => _log(
    MergeAnalyticsEvents.mergeDiscoveryOpened,
    {MergeAnalyticsParams.itemId: itemId},
  );

  /// Analytics must never break the feature that triggered it.
  void _log(String name, [Map<String, Object>? parameters]) {
    try {
      _analytics.logEvent(name, parameters: parameters);
    } on Object {
      // Best effort.
    }
  }
}
