import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/core/analytics/merge_analytics.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/usecases/deliver_merge_order.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_generator_dock.dart';

import '../../helpers/fake_analytics.dart';
import '../../helpers/fake_merge_board_use_cases.dart';

const _a1 = MergeItem(chainId: 'renaissance', level: 1);
const _a2 = MergeItem(chainId: 'renaissance', level: 2);
const _b1 = MergeItem(chainId: 'europe', level: 1);

const _spawned = MergeEventResult(
  saved: true,
  spawned: true,
  spawnedItem: _a1,
  energy: 9,
);

MergeBoard _board(Map<int, MergeItem> items) {
  var board = MergeBoard.empty();
  items.forEach((index, item) => board = board.withItem(index, item));
  return board;
}

MergePlayerState _player({int energy = 10, MergeBoard? board}) {
  return MergePlayerState(
    boardSnapshot: (board ?? MergeBoard.empty()).toSnapshot(),
    energy: energy,
    energyMax: 100,
    energyUpdatedAt: DateTime.utc(2026, 12, 12, 9),
    energyRegenSeconds: 120,
    coins: 0,
    museumStage: 1,
    unlocks: const ['generator:easel'],
    orders: const [],
    discoveries: const [],
    serverTime: DateTime.utc(2026, 12, 12, 9),
  );
}

class _GetState implements IGetMergeState {
  _GetState(this.player);

  final MergePlayerState player;

  @override
  Future<MergePlayerState> call() async => player;
}

class _GetCatalog implements IGetMergeCatalog {
  @override
  Future<MergeCatalog> call() async =>
      const MergeCatalog(items: [], orders: [], museumStages: []);
}

class _Watch implements IWatchMergeState {
  final updates = StreamController<MergePlayerState>.broadcast();

  @override
  Stream<MergePlayerState> call() => updates.stream;
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _NoDeliver implements IDeliverMergeOrder {
  @override
  Future<MergeEventResult> call({
    required String orderId,
    required List<MergeItemRef> items,
    required MergeBoard boardAfter,
  }) async => const MergeEventResult(saved: false);
}

void main() {
  late _Watch watch;
  late FakeSpawnMergeItem spawn;
  late FakeSaveMergeBoard save;

  setUp(() {
    watch = _Watch();
    spawn = FakeSpawnMergeItem([_spawned]);
    save = FakeSaveMergeBoard();
  });

  tearDown(() async => watch.updates.close());

  Future<MergeBloc> started({MergePlayerState? player}) async {
    final bloc = MergeBloc(
      _GetState(player ?? _player()),
      _GetCatalog(),
      watch,
      MergeAnalytics(FakeAnalytics()),
      spawn,
      FakeMergeItems(),
      save,
      _NoDeliver(),
    );
    addTearDown(bloc.close);
    bloc.add(const MergeStarted());
    await _settle();
    return bloc;
  }

  group('spawn', () {
    test('places the returned item and saves the board', () async {
      final bloc = await started();

      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      expect(spawn.generators, ['easel']);
      expect(bloc.state.board.itemAt(0), _a1);
      expect(bloc.state.energy, 9);
      expect(bloc.state.spawning, isFalse);
      expect(save.saved.single, bloc.state.board);
    });

    test('puts the item in the first free cell', () async {
      final bloc = await started(
        player: _player(board: _board({0: _b1, 1: _b1})),
      );

      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      expect(bloc.state.board.itemAt(2), _a1);
    });

    test('a full board spawns nothing and says so', () async {
      final full = MergeBoard.fromCells(
        List.generate(MergeBoard.cellCount, (_) => _b1),
      );
      final bloc = await started(player: _player(board: full));

      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      expect(spawn.generators, isEmpty);
      expect(bloc.state.feedback, MergeFeedback.boardFull);
      expect(bloc.state.feedbackMessage, mergeFeedbackBoardFull);
      expect(save.saved, isEmpty);
    });

    test('without energy it spawns nothing and says so', () async {
      final bloc = await started(player: _player(energy: 0));

      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      expect(spawn.generators, isEmpty);
      expect(bloc.state.feedback, MergeFeedback.noEnergy);
      expect(bloc.state.feedbackMessage, mergeFeedbackNoEnergy);
    });

    test('a server rejection for energy shows the real energy', () async {
      spawn = FakeSpawnMergeItem([
        const MergeEventResult(
          saved: false,
          rejectionReason: 'no_energy',
          energy: 0,
        ),
      ]);
      final bloc = await started();

      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      expect(bloc.state.feedback, MergeFeedback.noEnergy);
      expect(bloc.state.energy, 0);
      expect(bloc.state.board.itemCount, 0);
      expect(save.saved, isEmpty);
    });

    test('a server rejection for a locked generator says so', () async {
      spawn = FakeSpawnMergeItem([
        const MergeEventResult(
          saved: false,
          rejectionReason: 'generator_locked',
          energy: 10,
        ),
      ]);
      final bloc = await started();

      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.globe));
      await _settle();

      expect(bloc.state.feedback, MergeFeedback.generatorLocked);
    });

    test('an event failure keeps the board and says so', () async {
      spawn = FakeSpawnMergeItem([Exception('boom')]);
      final bloc = await started();

      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      expect(bloc.state.feedback, MergeFeedback.spawnFailed);
      expect(bloc.state.spawning, isFalse);
      expect(bloc.state.board.itemCount, 0);
      expect(save.saved, isEmpty);
    });

    test('a spawn after a failure works', () async {
      spawn = FakeSpawnMergeItem([Exception('boom'), _spawned]);
      final bloc = await started();

      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();
      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      expect(bloc.state.board.itemAt(0), _a1);
      expect(bloc.state.feedback, isNull);
    });

    test('a failed save does not undo the spawn', () async {
      save.error = Exception('offline');
      final bloc = await started();

      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      expect(bloc.state.board.itemAt(0), _a1);
      expect(bloc.state.feedback, isNull);
    });

    test('a player update keeps the local board', () async {
      final bloc = await started();
      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      watch.updates.add(_player(energy: 9));
      await _settle();

      expect(bloc.state.board.itemAt(0), _a1);
      expect(bloc.state.energy, 9);
    });
  });

  group('select and merge', () {
    test('tapping an item picks it, and again drops the pick', () async {
      final bloc = await started(player: _player(board: _board({0: _a1})));

      bloc.add(const MergeCellTapped(0));
      await _settle();
      expect(bloc.state.selectedIndex, 0);

      bloc.add(const MergeCellTapped(0));
      await _settle();
      expect(bloc.state.selectedIndex, isNull);
    });

    test('tapping an empty cell with nothing picked does nothing', () async {
      final bloc = await started();

      bloc.add(const MergeCellTapped(5));
      await _settle();

      expect(bloc.state.selectedIndex, isNull);
    });

    test('the picked item shows which cells it merges with', () async {
      final bloc = await started(
        player: _player(board: _board({0: _a1, 3: _a1, 4: _b1})),
      );

      bloc.add(const MergeCellTapped(0));
      await _settle();

      expect(bloc.state.mergeReadyIndexes, {3});
    });

    test('picking one item and tapping its match merges them', () async {
      final bloc = await started(
        player: _player(board: _board({0: _a1, 3: _a1})),
      );

      bloc.add(const MergeCellTapped(0));
      bloc.add(const MergeCellTapped(3));
      await _settle();

      expect(bloc.state.board.itemAt(0), isNull);
      expect(bloc.state.board.itemAt(3), _a2);
      expect(bloc.state.selectedIndex, isNull);
    });

    test('tapping an item that does not match picks that one', () async {
      final bloc = await started(
        player: _player(board: _board({0: _a1, 3: _b1})),
      );

      bloc.add(const MergeCellTapped(0));
      bloc.add(const MergeCellTapped(3));
      await _settle();

      expect(bloc.state.selectedIndex, 3);
      expect(bloc.state.board.itemCount, 2);
    });

    test('tapping a free cell moves the picked item there', () async {
      final bloc = await started(player: _player(board: _board({0: _a1})));

      bloc.add(const MergeCellTapped(0));
      bloc.add(const MergeCellTapped(8));
      await _settle();

      expect(bloc.state.board.itemAt(0), isNull);
      expect(bloc.state.board.itemAt(8), _a1);
    });

    test('dropping an item on its match merges them', () async {
      final bloc = await started(
        player: _player(board: _board({0: _a1, 3: _a1})),
      );

      bloc.add(const MergeItemDropped(from: 0, to: 3));
      await _settle();

      expect(bloc.state.board.itemAt(3), _a2);
      expect(bloc.state.board.itemCount, 1);
    });

    test('dropping on an item that does not match changes nothing', () async {
      final board = _board({0: _a1, 3: _b1});
      final bloc = await started(player: _player(board: board));

      bloc.add(const MergeItemDropped(from: 0, to: 3));
      await _settle();

      expect(bloc.state.board, board);
      expect(bloc.state.localBoard, isNull);
    });

    test('a max level item does not merge', () async {
      const top = MergeItem(chainId: 'europe', level: MergeItem.maxLevel);
      final bloc = await started(
        player: _player(board: _board({0: top, 1: top})),
      );

      bloc.add(const MergeItemDropped(from: 0, to: 1));
      await _settle();

      expect(bloc.state.board.itemCount, 2);
    });

    test('merges are saved once after a short pause', () async {
      final bloc = await started(
        player: _player(board: _board({0: _a1, 3: _a1, 4: _a2})),
      );

      bloc.add(const MergeItemDropped(from: 0, to: 3));
      bloc.add(const MergeItemDropped(from: 3, to: 4));
      await _settle();
      expect(save.saved, isEmpty);

      await Future<void>.delayed(
        MergeBloc.saveDebounce + const Duration(milliseconds: 100),
      );

      expect(save.saved, hasLength(1));
      expect(
        save.saved.single.itemAt(4),
        const MergeItem(chainId: 'renaissance', level: 3),
      );
    });

    test('a failed save is tried again with the next save', () async {
      save.error = Exception('offline');
      final bloc = await started(
        player: _player(board: _board({0: _a1, 3: _a1})),
      );

      bloc.add(const MergeItemDropped(from: 0, to: 3));
      await Future<void>.delayed(
        MergeBloc.saveDebounce + const Duration(milliseconds: 100),
      );
      expect(save.saved, hasLength(1));

      save.error = null;
      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();

      expect(save.saved, hasLength(2));
      expect(save.saved.last, bloc.state.board);
    });

    test('closing the screen saves moves still waiting', () async {
      final bloc = await started(
        player: _player(board: _board({0: _a1, 3: _a1})),
      );

      bloc.add(const MergeItemDropped(from: 0, to: 3));
      await _settle();
      await bloc.close();
      await _settle();

      expect(save.saved, hasLength(1));
      expect(save.saved.single.itemAt(3), _a2);
    });
  });

  group('feedback', () {
    test('the message goes away after a while', () async {
      final bloc = await started(player: _player(energy: 0));
      bloc.add(const MergeSpawnRequested(MergeGeneratorKind.easel));
      await _settle();
      expect(bloc.state.feedback, isNotNull);

      bloc.add(const MergeFeedbackExpired());
      await _settle();

      expect(bloc.state.feedback, isNull);
    });
  });
}
