import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_engine.dart';

abstract interface class IMergeItems {
  /// Merges the item at [from] into the item at [to] on [board], locally.
  /// Returns null when the two cannot merge.
  MergeResult? call(MergeBoard board, {required int from, required int to});
}

@Injectable(as: IMergeItems)
class MergeItems implements IMergeItems {
  const MergeItems();

  @override
  MergeResult? call(MergeBoard board, {required int from, required int to}) {
    return MergeEngine.merge(board, from: from, to: to);
  }
}
