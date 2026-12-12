import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';

abstract interface class IGetMergeState {
  /// The signed-in player's Merge state, created on first use.
  Future<MergePlayerState> call();
}

@Injectable(as: IGetMergeState)
class GetMergeState implements IGetMergeState {
  GetMergeState(this._repository);

  final IMergeRepository _repository;

  @override
  Future<MergePlayerState> call() => _repository.getState();
}
