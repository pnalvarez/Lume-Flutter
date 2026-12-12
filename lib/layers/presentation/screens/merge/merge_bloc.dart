import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/core/analytics/merge_analytics.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

@injectable
final class MergeBloc extends Bloc<MergeEvent, MergeState> {
  MergeBloc(this._getState, this._getCatalog, this._watchState, this._analytics)
    : super(const MergeState()) {
    on<MergeStarted>(_onOpened);
    on<MergeRetried>(_onLoad);
    on<MergeDiscoveriesFound>(_onDiscoveriesFound);
    on<MergeDiscoveryShown>(_onDiscoveryShown);
    on<MergeDiscoveryDismissed>(_onDiscoveryDismissed);
  }

  final IGetMergeState _getState;
  final IGetMergeCatalog _getCatalog;
  final IWatchMergeState _watchState;
  final IMergeAnalytics _analytics;

  /// Logs `merge_opened` once per screen open, then loads. A retry only
  /// loads again, so it never counts as another open.
  Future<void> _onOpened(MergeStarted event, Emitter<MergeState> emit) {
    _analytics.mergeOpened();
    return _onLoad(event, emit);
  }

  /// Items whose modal was already queued in this session, so a dismissed item
  /// is not shown again if the same id is found twice.
  final Set<String> _queuedDiscoveryIds = {};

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

  /// Queues the modal of each item once; an item already queued (waiting or
  /// dismissed) or missing from the catalog is skipped.
  void _onDiscoveriesFound(
    MergeDiscoveriesFound event,
    Emitter<MergeState> emit,
  ) {
    final catalog = state.catalog;
    if (catalog == null) return;
    final queue = [...state.discoveryQueue];
    for (final id in event.itemIds) {
      if (catalog.itemById(id) != null && _queuedDiscoveryIds.add(id)) {
        queue.add(id);
      }
    }
    if (queue.length == state.discoveryQueue.length) return;
    emit(state.copyWith(discoveryQueue: queue));
  }

  void _onDiscoveryShown(MergeDiscoveryShown event, Emitter<MergeState> emit) {
    final discovery = state.currentDiscovery;
    if (discovery == null) return;
    _analytics.discoveryOpened(itemId: discovery.itemId);
  }

  void _onDiscoveryDismissed(
    MergeDiscoveryDismissed event,
    Emitter<MergeState> emit,
  ) {
    if (state.discoveryQueue.isEmpty) return;
    emit(state.copyWith(discoveryQueue: state.discoveryQueue.sublist(1)));
  }

  static MergeStatus _failureStatus(Object error) {
    return error is ApiNetworkException || error is ApiTimeoutException
        ? MergeStatus.offline
        : MergeStatus.error;
  }
}
