import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_engine.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/usecases/merge_items.dart';
import 'package:lume/layers/domain/usecases/save_merge_board.dart';
import 'package:lume/layers/domain/usecases/spawn_merge_item.dart';

/// Answers each spawn with the next of [results]; an Exception in the list is
/// thrown instead of returned. The last answer repeats.
class FakeSpawnMergeItem implements ISpawnMergeItem {
  FakeSpawnMergeItem(this.results);

  final List<Object> results;
  final generators = <String>[];

  @override
  Future<MergeEventResult> call({required String generator}) async {
    final next =
        results[generators.length < results.length
            ? generators.length
            : results.length - 1];
    generators.add(generator);
    if (next is MergeEventResult) return next;
    throw next;
  }
}

/// Records the saved boards. Set [error] to make saving fail.
class FakeSaveMergeBoard implements ISaveMergeBoard {
  final saved = <MergeBoard>[];
  Object? error;

  @override
  Future<MergeEventResult> call(MergeBoard board) async {
    saved.add(board);
    if (error != null) throw error!;
    return const MergeEventResult(saved: true);
  }
}

/// The real engine rules without DI.
class FakeMergeItems implements IMergeItems {
  @override
  MergeResult? call(MergeBoard board, {required int from, required int to}) {
    return MergeEngine.merge(board, from: from, to: to);
  }
}
