import 'package:injectable/injectable.dart';
import 'package:lume/layers/data/datasource/merge_remote_data_source.dart';
import 'package:lume/layers/data/mappers/merge_mapper.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';

@LazySingleton(as: IMergeRepository)
final class MergeRepository implements IMergeRepository {
  MergeRepository(this._dataSource);

  final IMergeRemoteDataSource _dataSource;

  @override
  Future<MergeCatalog> getCatalog() async {
    final data = await _dataSource.fetchCatalog();
    return MergeCatalogMapper.toDomain(data);
  }

  @override
  Future<MergePlayerState> getState() async {
    final data = await _dataSource.fetchState();
    return MergePlayerStateMapper.toDomain(data);
  }

  /// Subscribes to the player row before the first read. The channel needs a
  /// moment to join, so the data source also ticks once it has joined and that
  /// tick re-reads: a change made in between is not lost. Each tick re-reads
  /// the state instead of patching it: orders and discoveries live in other
  /// tables and the energy is recomputed on the server clock. Ticks that
  /// arrive during a read are coalesced into one more read.
  ///
  /// `merge_get_state` can itself update the row (first use, energy
  /// regeneration), which costs one extra read.
  @override
  Stream<MergePlayerState> watchState() {
    return Stream<MergePlayerState>.multi((controller) {
      var closed = false;
      var refreshing = false;
      var dirty = false;

      Future<void> refresh() async {
        if (refreshing) {
          dirty = true;
          return;
        }
        refreshing = true;
        try {
          do {
            dirty = false;
            final state = await getState();
            if (closed) return;
            controller.add(state);
          } while (dirty && !closed);
        } on Object catch (error, stackTrace) {
          if (!closed) controller.addError(error, stackTrace);
        } finally {
          refreshing = false;
        }
      }

      final subscription = _dataSource.watchPlayerChanges().listen(
        (_) => refresh(),
        onError: controller.addError,
      );
      controller.onCancel = () {
        closed = true;
        return subscription.cancel();
      };

      refresh();
    });
  }

  @override
  Future<MergeEventResult> emitEvent({
    required String type,
    required Map<String, Object?> payload,
    required String eventId,
  }) async {
    final data = await _dataSource.emitEvent(
      type: type,
      payload: payload,
      eventId: eventId,
    );
    return MergeEventResultMapper.toDomain(data);
  }
}
