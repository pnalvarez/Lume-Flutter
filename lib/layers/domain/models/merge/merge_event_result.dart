/// Event types the app may emit through `merge_emit_event`.
abstract final class MergeEventTypes {
  const MergeEventTypes._();

  /// The board snapshot after a move. Payload: `{"board": snapshot}`.
  static const boardSaved = 'board_saved';

  /// Buys a museum stage with coins. Payload: `{"stage": 2..5}`.
  static const stageUnlockRequested = 'stage_unlock_requested';
}

/// What the backend handler answered for an emitted event. A repeated event id
/// returns the result of the first run.
class MergeEventResult {
  const MergeEventResult({
    required this.saved,
    this.newDiscoveryItemIds = const [],
  });

  /// Whether the handler stored the event's effect.
  final bool saved;

  /// Catalog item ids discovered for the first time by this event.
  final List<String> newDiscoveryItemIds;
}
