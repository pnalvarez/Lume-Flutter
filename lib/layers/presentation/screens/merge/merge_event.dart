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
