import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_event_id.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';

abstract interface class ISaveMergeBoard {
  /// Saves [board] as a `board_saved` event so it survives a restart.
  Future<MergeEventResult> call(MergeBoard board);
}

@Injectable(as: ISaveMergeBoard)
class SaveMergeBoard implements ISaveMergeBoard {
  SaveMergeBoard(this._repository);

  final IMergeRepository _repository;

  @override
  Future<MergeEventResult> call(MergeBoard board) {
    return _repository.emitEvent(
      type: MergeEventTypes.boardSaved,
      payload: {'board': board.toSnapshot()},
      eventId: newMergeEventId(),
    );
  }
}
