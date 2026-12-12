import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';

abstract interface class IRequestMergeStageUnlock {
  /// Asks the backend to buy museum [stage] with coins. [eventId] is the
  /// idempotency key: repeating it spends the coins once.
  Future<MergeEventResult> call({required int stage, required String eventId});
}

@Injectable(as: IRequestMergeStageUnlock)
class RequestMergeStageUnlock implements IRequestMergeStageUnlock {
  RequestMergeStageUnlock(this._repository);

  final IMergeRepository _repository;

  @override
  Future<MergeEventResult> call({
    required int stage,
    required String eventId,
  }) {
    return _repository.emitEvent(
      type: MergeEventTypes.stageUnlockRequested,
      payload: {'stage': stage},
      eventId: eventId,
    );
  }
}
