import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/core/analytics/merge_analytics.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/usecases/deliver_merge_order.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_delivery_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

@injectable
final class MergeBloc extends Bloc<MergeEvent, MergeState> {
  MergeBloc(
    this._getState,
    this._getCatalog,
    this._watchState,
    this._analytics,
    this._deliverOrder,
  ) : super(const MergeState()) {
    on<MergeStarted>(_onOpened);
    on<MergeRetried>(_onLoad);
    on<MergeOrderDeliveryRequested>(_onDeliveryRequested);
    on<MergeDeliveryDismissed>(_onDeliveryDismissed);
  }

  final IGetMergeState _getState;
  final IGetMergeCatalog _getCatalog;
  final IWatchMergeState _watchState;
  final IMergeAnalytics _analytics;
  final IDeliverMergeOrder _deliverOrder;

  /// Logs `merge_opened` once per screen open, then loads. A retry only
  /// loads again, so it never counts as another open.
  Future<void> _onOpened(MergeStarted event, Emitter<MergeState> emit) {
    _analytics.mergeOpened();
    return _onLoad(event, emit);
  }

  /// Loads the state and the catalog, then follows the player's row so energy
  /// earned elsewhere (learning, regeneration) shows up without a call from
  /// the app. A failed refresh after the first load keeps the last state.
  Future<void> _onLoad(MergeEvent event, Emitter<MergeState> emit) async {
    emit(const MergeState());
    try {
      final player = await _getState();
      final catalog = await _getCatalog();
      emit(
        MergeState(status: MergeStatus.ready, player: player, catalog: catalog),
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

  /// Delivers an order with items from the board. The server decides: it pays
  /// the coins and issues the next order, and the state is read again so the
  /// board, the coins and the new order come from its answer.
  Future<void> _onDeliveryRequested(
    MergeOrderDeliveryRequested event,
    Emitter<MergeState> emit,
  ) async {
    if (!state.canDeliver) return;
    final plan = state.deliveryPlanFor(event.orderId);
    if (plan == null) {
      emit(
        state.copyWith(
          delivery: MergeDeliveryState(
            status: MergeDeliveryStatus.missingItems,
            orderId: event.orderId,
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        delivery: MergeDeliveryState(
          status: MergeDeliveryStatus.delivering,
          orderId: event.orderId,
        ),
      ),
    );

    MergeDeliveryStatus failure;
    try {
      final result = await _deliverOrder(
        orderId: event.orderId,
        items: plan.order.requiredItems,
        boardAfter: plan.boardAfter,
      );
      if (result.delivered) {
        final player = await _refreshedPlayer();
        final catalog = state.catalog;
        emit(
          state.copyWith(
            player: player,
            delivery: MergeDeliveryState(
              status: MergeDeliveryStatus.delivered,
              orderId: event.orderId,
              reaction: catalog == null
                  ? null
                  : MergeDeliveryReaction.from(
                      order: plan.order,
                      catalog: catalog,
                      coinsAwarded: result.coinsAwarded,
                    ),
            ),
          ),
        );
        return;
      }
      failure = MergeDeliveryStatus.rejected;
    } on ApiHttpException {
      failure = MergeDeliveryStatus.rejected;
    } on Object {
      failure = MergeDeliveryStatus.failed;
    }

    // A refused order may be gone or already delivered: show the true state.
    final player = failure == MergeDeliveryStatus.rejected
        ? await _refreshedPlayer()
        : null;
    emit(
      state.copyWith(
        player: player,
        delivery: MergeDeliveryState(status: failure, orderId: event.orderId),
      ),
    );
  }

  void _onDeliveryDismissed(
    MergeDeliveryDismissed event,
    Emitter<MergeState> emit,
  ) {
    if (state.delivery.isBusy) return;
    emit(state.copyWith(delivery: const MergeDeliveryState()));
  }

  /// The player's state from the server, or null when it cannot be read; the
  /// realtime watch then brings it in later.
  Future<MergePlayerState?> _refreshedPlayer() async {
    try {
      return await _getState();
    } on Object {
      return null;
    }
  }

  static MergeStatus _failureStatus(Object error) {
    return error is ApiNetworkException || error is ApiTimeoutException
        ? MergeStatus.offline
        : MergeStatus.error;
  }
}
