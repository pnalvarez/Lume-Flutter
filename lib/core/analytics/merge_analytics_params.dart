import 'package:lume/core/analytics/analytics.dart';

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
