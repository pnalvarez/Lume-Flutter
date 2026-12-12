import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';

abstract interface class IMergeRepository {
  /// The Merge catalog. Falls back to the cached copy when the backend cannot
  /// be reached.
  Future<MergeCatalog> getCatalog();

  /// The signed-in player's state, created on first use. Needs a connection.
  Future<MergePlayerState> getState();

  /// The player's state now and after every change to their player row.
  ///
  /// A failed refresh is delivered as a stream error; the stream keeps running.
  Stream<MergePlayerState> watchState();

  /// Emits a backend event. [eventId] is the idempotency key: repeating it
  /// returns the first result and applies the effect once.
  Future<MergeEventResult> emitEvent({
    required String type,
    required Map<String, Object?> payload,
    required String eventId,
  });
}
