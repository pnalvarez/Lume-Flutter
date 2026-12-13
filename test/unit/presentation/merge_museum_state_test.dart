import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_state.dart';

const _catalog = MergeCatalog(
  items: [],
  orders: [],
  museumStages: [
    MergeCatalogMuseumStage(
      stage: 2,
      name: 'Galeria do Mundo',
      coinCost: 100,
      unlocks: ['generator:globe', 'unknown:key'],
    ),
    MergeCatalogMuseumStage(
      stage: 1,
      name: 'Salão de Entrada',
      coinCost: 0,
      unlocks: ['generator:easel'],
    ),
    MergeCatalogMuseumStage(
      stage: 3,
      name: 'Ala da Pintura',
      coinCost: 250,
      unlocks: ['wing:painting'],
    ),
  ],
);

MergeMuseumState _state({
  int stage = 1,
  int coins = 0,
  bool unlocking = false,
  MergeStatus status = MergeStatus.ready,
}) {
  final now = DateTime.utc(2026, 12, 12);
  return MergeMuseumState(
    status: status,
    catalog: _catalog,
    unlocking: unlocking,
    player: MergePlayerState(
      boardSnapshot: const {},
      energy: 10,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: coins,
      museumStage: stage,
      orders: const [],
      discoveries: const [],
      serverTime: now,
    ),
  );
}

void main() {
  test('stages are sorted and marked reached, next and locked', () {
    final stages = _state().stages;

    expect(stages.map((s) => s.stage), [1, 2, 3]);
    expect(stages.map((s) => s.status), [
      MergeMuseumStageStatus.reached,
      MergeMuseumStageStatus.next,
      MergeMuseumStageStatus.locked,
    ]);
  });

  test('unlock labels map known keys and drop unknown ones', () {
    expect(_state().stages[1].unlockLabels, [mergeMuseumUnlockGeneratorGlobe]);
  });

  test('progress is the share of stages reached', () {
    expect(_state().progress, closeTo(1 / 3, 0.0001));
    expect(_state(stage: 3).progress, 1);
    expect(const MergeMuseumState().progress, 0);
  });

  test('cannot unlock without enough coins and reports what is missing', () {
    final state = _state(coins: 40);

    expect(state.canUnlock, isFalse);
    expect(state.missingCoins, 60);
  });

  test('can unlock with exactly the coins of the next stage', () {
    final state = _state(coins: 100);

    expect(state.canUnlock, isTrue);
    expect(state.missingCoins, 0);
    expect(state.nextStage?.stage, 2);
  });

  test('cannot unlock while a purchase is in flight', () {
    expect(_state(coins: 500, unlocking: true).canUnlock, isFalse);
  });

  test('the last stage reached completes the museum', () {
    final state = _state(stage: 3, coins: 999);

    expect(state.isComplete, isTrue);
    expect(state.nextStage, isNull);
    expect(state.canUnlock, isFalse);
  });

  test('only the first five stages are visible', () {
    final catalog = MergeCatalog(
      items: const [],
      orders: const [],
      museumStages: [
        for (var i = 1; i <= 7; i++)
          MergeCatalogMuseumStage(
            stage: i,
            name: 'Estágio $i',
            coinCost: i * 10,
            unlocks: const [],
          ),
      ],
    );

    final state = MergeMuseumState(
      status: MergeStatus.ready,
      catalog: catalog,
      player: _state().player,
    );

    expect(state.stageCount, 5);
  });

  test('loading state is not ready and cannot unlock', () {
    const state = MergeMuseumState();

    expect(state.isLoading, isTrue);
    expect(state.isReady, isFalse);
    expect(state.canUnlock, isFalse);
  });
}
