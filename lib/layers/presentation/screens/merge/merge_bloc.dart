import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:lume/core/analytics/merge_analytics.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_engine.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/merge_items.dart';
import 'package:lume/layers/domain/usecases/save_merge_board.dart';
import 'package:lume/layers/domain/usecases/spawn_merge_item.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

@injectable
final class MergeBloc extends Bloc<MergeEvent, MergeState> {
  MergeBloc(
    this._getState,
    this._getCatalog,
    this._watchState,
    this._analytics,
    this._spawnItem,
    this._mergeItems,
    this._saveBoard,
  ) : super(const MergeState()) {
    on<MergeStarted>(_onOpened);
    on<MergeRetried>(_onLoad);
    on<MergeDiscoveriesFound>(_onDiscoveriesFound);
    on<MergeDiscoveryShown>(_onDiscoveryShown);
    on<MergeDiscoveryDismissed>(_onDiscoveryDismissed);
    on<MergeSpawnRequested>(_onSpawnRequested);
    on<MergeCellTapped>(_onCellTapped);
    on<MergeItemDropped>(_onItemDropped);
    on<MergeBoardSaveDue>(_onSaveDue);
    on<MergeFeedbackExpired>(_onFeedbackExpired);
  }

  /// Pause after the last move before the board is saved.
  static const Duration saveDebounce = Duration(seconds: 1);

  /// How long a board message stays.
  static const Duration feedbackDuration = Duration(seconds: 3);

  final IGetMergeState _getState;
  final IGetMergeCatalog _getCatalog;
  final IWatchMergeState _watchState;
  final IMergeAnalytics _analytics;
  final ISpawnMergeItem _spawnItem;
  final IMergeItems _mergeItems;
  final ISaveMergeBoard _saveBoard;

  Timer? _saveTimer;
  Timer? _feedbackTimer;

  /// The local board has moves the server does not have yet.
  bool _dirty = false;
  bool _saving = false;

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
      onData: (player) => state.copyWith(player: player, energyOverride: null),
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

  /// Spends energy on the server and places the item it returns in the first
  /// free cell. The board is saved right away.
  Future<void> _onSpawnRequested(
    MergeSpawnRequested event,
    Emitter<MergeState> emit,
  ) async {
    if (!state.isReady || state.spawning) return;
    if (state.boardFull) {
      _showFeedback(emit, MergeFeedback.boardFull);
      return;
    }
    if (state.energyEmpty) {
      _showFeedback(emit, MergeFeedback.noEnergy);
      return;
    }

    emit(state.copyWith(spawning: true, selectedIndex: null, feedback: null));
    try {
      final result = await _spawnItem(generator: event.generator.name);
      final item = result.spawnedItem;
      if (!result.spawned || item == null) {
        emit(state.copyWith(spawning: false, energyOverride: result.energy));
        _showFeedback(emit, _rejectionFeedback(result.rejectionReason));
        return;
      }

      final board = MergeEngine.spawn(state.board, chainId: item.chainId);
      if (board == null) {
        emit(state.copyWith(spawning: false, energyOverride: result.energy));
        _showFeedback(emit, MergeFeedback.boardFull);
        return;
      }
      emit(
        state.copyWith(
          localBoard: board,
          spawning: false,
          energyOverride: result.energy,
        ),
      );
      _dirty = true;
      await _save();
    } on Object {
      emit(state.copyWith(spawning: false));
      _showFeedback(emit, MergeFeedback.spawnFailed);
    }
  }

  void _onCellTapped(MergeCellTapped event, Emitter<MergeState> emit) {
    if (!state.isReady || !MergeBoard.isValidIndex(event.index)) return;
    final picked = state.selectedIndex;
    final tapped = state.board.itemAt(event.index);

    if (picked == null || picked == event.index) {
      final pick = picked == null && tapped != null ? event.index : null;
      emit(state.copyWith(selectedIndex: pick, feedback: null));
      return;
    }
    if (_moveItem(emit, from: picked, to: event.index)) return;
    // Not a merge and the cell is taken: pick the tapped item instead.
    emit(state.copyWith(selectedIndex: event.index));
  }

  void _onItemDropped(MergeItemDropped event, Emitter<MergeState> emit) {
    if (!state.isReady) return;
    _moveItem(emit, from: event.from, to: event.to);
  }

  /// Merges the item at [from] into [to] when they match, or moves it when
  /// [to] is free. Returns false when neither is possible.
  bool _moveItem(
    Emitter<MergeState> emit, {
    required int from,
    required int to,
  }) {
    if (!MergeBoard.isValidIndex(from) || !MergeBoard.isValidIndex(to)) {
      return false;
    }
    final board = state.board;
    final source = board.itemAt(from);
    if (source == null || from == to) return false;

    final MergeBoard? next;
    if (board.itemAt(to) == null) {
      next = board.withItem(from, null).withItem(to, source);
    } else {
      next = _mergeItems(board, from: from, to: to)?.board;
    }
    if (next == null) return false;

    emit(state.copyWith(localBoard: next, selectedIndex: null, feedback: null));
    _scheduleSave();
    return true;
  }

  void _scheduleSave() {
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDebounce, () {
      if (!isClosed) add(const MergeBoardSaveDue());
    });
  }

  Future<void> _onSaveDue(MergeBoardSaveDue event, Emitter<MergeState> emit) {
    return _save();
  }

  /// Saves the local board. A failed save keeps the board marked unsaved, so
  /// the next move or spawn tries again.
  Future<void> _save() async {
    final board = state.localBoard;
    if (board == null || !_dirty) return;
    _saveTimer?.cancel();
    if (_saving) {
      _scheduleSave();
      return;
    }

    _saving = true;
    _dirty = false;
    try {
      await _saveBoard(board);
    } on Object {
      _dirty = true;
    } finally {
      _saving = false;
    }
  }

  void _showFeedback(Emitter<MergeState> emit, MergeFeedback feedback) {
    emit(state.copyWith(feedback: feedback));
    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(feedbackDuration, () {
      if (!isClosed) add(const MergeFeedbackExpired());
    });
  }

  void _onFeedbackExpired(
    MergeFeedbackExpired event,
    Emitter<MergeState> emit,
  ) {
    emit(state.copyWith(feedback: null));
  }

  static MergeFeedback _rejectionFeedback(String? reason) => switch (reason) {
    'no_energy' => MergeFeedback.noEnergy,
    'generator_locked' => MergeFeedback.generatorLocked,
    _ => MergeFeedback.spawnFailed,
  };

  /// Saves moves still waiting for the pause, so leaving the screen keeps the
  /// board.
  @override
  Future<void> close() {
    _saveTimer?.cancel();
    _feedbackTimer?.cancel();
    final board = state.localBoard;
    if (_dirty && board != null) {
      unawaited(_saveBoard(board).then<void>((_) {}, onError: (Object _) {}));
    }
    return super.close();
  }

  static MergeStatus _failureStatus(Object error) {
    return error is ApiNetworkException || error is ApiTimeoutException
        ? MergeStatus.offline
        : MergeStatus.error;
  }
}
