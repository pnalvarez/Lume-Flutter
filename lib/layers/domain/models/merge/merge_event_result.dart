/// Event types the app may emit through `merge_emit_event`.
abstract final class MergeEventTypes {
  const MergeEventTypes._();

  /// The board snapshot after a move. Payload: `{"board": snapshot}`.
  static const boardSaved = 'board_saved';

  /// An order handed over. Payload: `{"order_id": id, "items": [{"chain",
  /// "level"}]}`. The items must be the order's required items.
  static const orderDelivered = 'order_delivered';
}

/// What the backend handler answered for an emitted event. A repeated event id
/// returns the result of the first run.
class MergeEventResult {
  const MergeEventResult({
    required this.saved,
    this.newDiscoveryItemIds = const [],
    this.delivered = false,
    this.orderId,
    this.coinsAwarded = 0,
    this.coins,
    this.newOrderIds = const [],
  });

  /// Whether the handler stored the event's effect.
  final bool saved;

  /// Catalog item ids discovered for the first time by this event.
  final List<String> newDiscoveryItemIds;

  /// Whether an `order_delivered` event was accepted and paid.
  final bool delivered;

  /// Catalog order id the delivery was for.
  final String? orderId;

  /// Coins credited by the delivery.
  final int coinsAwarded;

  /// Coin balance after the delivery; null when the event was not a delivery.
  final int? coins;

  /// Catalog order ids issued to the player by the delivery.
  final List<String> newOrderIds;
}
