import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';

abstract interface class IWatchMergeState {
  /// The state now and after every change to the player's row.
  Stream<MergePlayerState> call();
}

@Injectable(as: IWatchMergeState)
class WatchMergeState implements IWatchMergeState {
  WatchMergeState(this._repository);

  final IMergeRepository _repository;

  @override
  Stream<MergePlayerState> call() => _repository.watchState();
}
