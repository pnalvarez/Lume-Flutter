import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_event.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

@injectable
final class MergeAlbumBloc extends Bloc<MergeAlbumEvent, MergeAlbumState> {
  MergeAlbumBloc(this._getState, this._getCatalog, this._watchState)
    : super(const MergeAlbumState()) {
    on<MergeAlbumStarted>(_onStarted);
    on<MergeAlbumRetried>(_onStarted);
    on<MergeAlbumItemOpened>(_onItemOpened);
    on<MergeAlbumItemClosed>(_onItemClosed);
  }

  final IGetMergeState _getState;
  final IGetMergeCatalog _getCatalog;
  final IWatchMergeState _watchState;

  /// Loads the state and the catalog, then follows the player's row so a
  /// discovery made elsewhere shows up without a call from the app.
  Future<void> _onStarted(
    MergeAlbumEvent event,
    Emitter<MergeAlbumState> emit,
  ) async {
    emit(const MergeAlbumState());
    try {
      final player = await _getState();
      final catalog = await _getCatalog();
      emit(
        MergeAlbumState(
          status: MergeStatus.ready,
          player: player,
          catalog: catalog,
        ),
      );
    } on Object catch (error) {
      emit(MergeAlbumState(status: _failureStatus(error)));
      return;
    }

    await emit.forEach(
      _watchState(),
      onData: (player) => state.copyWith(player: player),
      onError: (_, _) => state,
    );
  }

  /// Opens the view of a discovered item. An item not found yet stays closed.
  void _onItemOpened(
    MergeAlbumItemOpened event,
    Emitter<MergeAlbumState> emit,
  ) {
    if (!state.canOpen(event.itemId)) return;
    emit(state.copyWith(openedItemId: event.itemId));
  }

  void _onItemClosed(
    MergeAlbumItemClosed event,
    Emitter<MergeAlbumState> emit,
  ) {
    if (state.openedItemId == null) return;
    emit(state.copyWith(clearOpenedItem: true));
  }

  static MergeStatus _failureStatus(Object error) {
    return error is ApiNetworkException || error is ApiTimeoutException
        ? MergeStatus.offline
        : MergeStatus.error;
  }
}
