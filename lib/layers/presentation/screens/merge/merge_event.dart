import 'package:flutter/foundation.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_generator_dock.dart';

@immutable
sealed class MergeEvent {
  const MergeEvent();
}

/// Opens the screen: loads the state and the catalog, then keeps watching
/// the player's state.
final class MergeStarted extends MergeEvent {
  const MergeStarted();
}

/// Tries the first load again after an error or while offline.
final class MergeRetried extends MergeEvent {
  const MergeRetried();
}

/// The player tapped the order [orderId] to deliver it.
final class MergeOrderDeliveryRequested extends MergeEvent {
  const MergeOrderDeliveryRequested(this.orderId);

  final String orderId;
}

/// The player closed the delivery reaction or the delivery notice.
final class MergeDeliveryDismissed extends MergeEvent {
  const MergeDeliveryDismissed();
}

/// The backend reported items the player created for the first time (the
/// `newDiscoveryItemIds` of a `board_saved` result). Queues the new discovery
/// modal, once per item.
final class MergeDiscoveriesFound extends MergeEvent {
  const MergeDiscoveriesFound(this.itemIds);

  /// Catalog item ids.
  final List<String> itemIds;
}

/// The modal of the first queued discovery is on screen.
final class MergeDiscoveryShown extends MergeEvent {
  const MergeDiscoveryShown();
}

/// The modal of the first queued discovery was closed; shows the next one.
final class MergeDiscoveryDismissed extends MergeEvent {
  const MergeDiscoveryDismissed();
}

/// A generator was tapped: spends energy on the server and places the item it
/// returns on the board.
final class MergeSpawnRequested extends MergeEvent {
  const MergeSpawnRequested(this.generator);

  final MergeGeneratorKind generator;
}

/// A board cell was tapped: picks an item, drops the picked item on the cell,
/// or clears the pick.
final class MergeCellTapped extends MergeEvent {
  const MergeCellTapped(this.index);

  final int index;
}

/// A dragged item was dropped on a cell: `(from, to)`.
final class MergeItemDropped extends MergeEvent {
  const MergeItemDropped({required this.from, required this.to});

  final int from;
  final int to;
}

/// The short pause after the last move is over: saves the board.
final class MergeBoardSaveDue extends MergeEvent {
  const MergeBoardSaveDue();
}

/// The board message was shown long enough.
final class MergeFeedbackExpired extends MergeEvent {
  const MergeFeedbackExpired();
}
