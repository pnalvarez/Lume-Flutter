import 'package:flutter/foundation.dart';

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
