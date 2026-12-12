import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

@injectable
final class MergeBloc extends Bloc<MergeEvent, MergeState> {
  MergeBloc(this._getState, this._getCatalog, this._watchState)
    : super(const MergeState()) {
    on<MergeStarted>(_onStarted);
    on<MergeRetried>(_onStarted);
  }

  final IGetMergeState _getState;
  final IGetMergeCatalog _getCatalog;
  final IWatchMergeState _watchState;

  /// Loads the state and the catalog, then follows the player's row so energy
  /// earned elsewhere (learning, regeneration) shows up without a call from
  /// the app. A failed refresh after the first load keeps the last state.
  Future<void> _onStarted(MergeEvent event, Emitter<MergeState> emit) async {
    emit(const MergeState());
    try {
      final player = await _getState();
      final catalog = await _getCatalog();
      emit(
        MergeState(
          status: MergeStatus.ready,
          player: player,
          catalog: catalog,
        ),
      );
    } on Object catch (error) {
      emit(MergeState(status: _failureStatus(error)));
      return;
    }

    await emit.forEach(
      _watchState(),
      onData: (player) => state.copyWith(player: player),
      onError: (_, _) => state,
    );
  }

  static MergeStatus _failureStatus(Object error) {
    return error is ApiNetworkException || error is ApiTimeoutException
        ? MergeStatus.offline
        : MergeStatus.error;
  }
}
