import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/helpers/merge_event_id.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/request_merge_stage_unlock.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_event.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_state.dart';

@injectable
final class MergeMuseumBloc extends Bloc<MergeMuseumEvent, MergeMuseumState> {
  MergeMuseumBloc(
    this._getState,
    this._getCatalog,
    this._watchState,
    this._requestUnlock,
  ) : super(const MergeMuseumState()) {
    on<MergeMuseumStarted>(_onStarted);
    on<MergeMuseumRetried>(_onStarted);
    on<MergeMuseumUnlockRequested>(_onUnlockRequested);
  }

  final IGetMergeState _getState;
  final IGetMergeCatalog _getCatalog;
  final IWatchMergeState _watchState;
  final IRequestMergeStageUnlock _requestUnlock;

  /// Idempotency key of a purchase that has not succeeded yet, so trying the
  /// same stage again after a failure cannot spend the coins twice.
  int? _pendingStage;
  String? _pendingEventId;

  /// Loads the state and the catalog, then follows the player's row so coins
  /// earned elsewhere show up without a call from the app.
  Future<void> _onStarted(
    MergeMuseumEvent event,
    Emitter<MergeMuseumState> emit,
  ) async {
    emit(const MergeMuseumState());
    try {
      final player = await _getState();
      final catalog = await _getCatalog();
      emit(
        MergeMuseumState(
          status: MergeStatus.ready,
          player: player,
          catalog: catalog,
        ),
      );
    } on Object catch (error) {
      emit(MergeMuseumState(status: _failureStatus(error)));
      return;
    }

    await emit.forEach(
      _watchState(),
      onData: (player) => state.copyWith(player: player),
      onError: (_, _) => state,
    );
  }

  Future<void> _onUnlockRequested(
    MergeMuseumUnlockRequested event,
    Emitter<MergeMuseumState> emit,
  ) async {
    final next = state.nextStage;
    if (next == null || !state.canUnlock) return;

    if (_pendingStage != next.stage) {
      _pendingStage = next.stage;
      _pendingEventId = newMergeEventId();
    }
    emit(state.copyWith(unlocking: true, unlockFailed: false));

    try {
      final result = await _requestUnlock(
        stage: next.stage,
        eventId: _pendingEventId!,
      );
      if (!result.saved) {
        emit(state.copyWith(unlocking: false, unlockFailed: true));
        return;
      }
    } on Object {
      emit(state.copyWith(unlocking: false, unlockFailed: true));
      return;
    }

    _pendingStage = null;
    _pendingEventId = null;

    // Read the new stage right away; the watcher would also deliver it.
    try {
      final player = await _getState();
      emit(state.copyWith(player: player, unlocking: false));
    } on Object {
      emit(state.copyWith(unlocking: false));
    }
  }

  static MergeStatus _failureStatus(Object error) {
    return error is ApiNetworkException || error is ApiTimeoutException
        ? MergeStatus.offline
        : MergeStatus.error;
  }
}
