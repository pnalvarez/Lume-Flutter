import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/merge/merge_event_id.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';

abstract interface class ISpawnMergeItem {
  /// Asks the server to spend energy and spawn a level-1 item of [generator]
  /// (`easel` or `globe`). Each call is a new event, so a rejection never
  /// blocks the next try.
  Future<MergeEventResult> call({required String generator});
}

@Injectable(as: ISpawnMergeItem)
class SpawnMergeItem implements ISpawnMergeItem {
  SpawnMergeItem(this._repository);

  final IMergeRepository _repository;

  @override
  Future<MergeEventResult> call({required String generator}) {
    return _repository.emitEvent(
      type: MergeEventTypes.spawnRequested,
      payload: {'generator': generator},
      eventId: newMergeEventId(),
    );
  }
}
