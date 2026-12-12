import 'package:flutter/foundation.dart';

@immutable
sealed class MergeMuseumEvent {
  const MergeMuseumEvent();
}

/// Opens the screen: loads the state and the catalog, then keeps watching
/// the player's state.
final class MergeMuseumStarted extends MergeMuseumEvent {
  const MergeMuseumStarted();
}

/// Tries the first load again after an error or while offline.
final class MergeMuseumRetried extends MergeMuseumEvent {
  const MergeMuseumRetried();
}

/// The player asked to buy the next museum stage.
final class MergeMuseumUnlockRequested extends MergeMuseumEvent {
  const MergeMuseumUnlockRequested();
}
