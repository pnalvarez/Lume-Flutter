import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/core/analytics/analytics.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_activity.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_event.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_state.dart';

@injectable
final class MergeRechargeBloc
    extends Bloc<MergeRechargeEvent, MergeRechargeState> {
  MergeRechargeBloc(this._getState, this._watchState, this._analytics)
    : super(const MergeRechargeState()) {
    on<MergeRechargeStarted>(_onStarted);
    on<MergeRechargeRetried>(_onStarted);
    on<MergeRechargeActivityPressed>(_onActivityPressed);
    on<MergeRechargeDestinationHandled>(
      (_, emit) => emit(state.copyWith(clearOpenDestination: true)),
    );
  }

  final IGetMergeState _getState;
  final IWatchMergeState _watchState;
  final IAnalytics _analytics;

  /// Loads the state, then follows the player's row so a grant made by the
  /// server (learning) ticks its row. A failed refresh keeps the last state.
  Future<void> _onStarted(
    MergeRechargeEvent event,
    Emitter<MergeRechargeState> emit,
  ) async {
    emit(const MergeRechargeState());
    try {
      final player = await _getState();
      emit(MergeRechargeState(status: MergeStatus.ready, player: player));
    } on Object catch (error) {
      emit(MergeRechargeState(status: _failureStatus(error)));
      return;
    }

    await emit.forEach(
      _watchState(),
      onData: (player) => state.copyWith(player: player),
      onError: (_, _) => state,
    );
  }

  void _onActivityPressed(
    MergeRechargeActivityPressed event,
    Emitter<MergeRechargeState> emit,
  ) {
    final destination = event.activity.destination;
    _analytics.logEvent(
      MergeRechargeAnalytics.eventFor(destination),
      parameters: {MergeRechargeAnalytics.activityParam: event.activity.name},
    );
    emit(state.copyWith(openDestination: destination));
  }

  static MergeStatus _failureStatus(Object error) {
    return error is ApiNetworkException || error is ApiTimeoutException
        ? MergeStatus.offline
        : MergeStatus.error;
  }
}
