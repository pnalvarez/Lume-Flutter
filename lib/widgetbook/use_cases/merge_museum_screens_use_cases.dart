import 'package:flutter/material.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_body.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_state.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

void _noop() {}

const _catalog = MergeCatalog(
  items: [],
  orders: [],
  museumStages: [
    MergeCatalogMuseumStage(
      stage: 1,
      name: 'Salão de Entrada',
      coinCost: 0,
      unlocks: ['generator:easel'],
    ),
    MergeCatalogMuseumStage(
      stage: 2,
      name: 'Galeria do Mundo',
      coinCost: 100,
      unlocks: ['generator:globe'],
    ),
    MergeCatalogMuseumStage(
      stage: 3,
      name: 'Ala da Pintura',
      coinCost: 250,
      unlocks: ['wing:painting'],
    ),
    MergeCatalogMuseumStage(
      stage: 4,
      name: 'Ala da História',
      coinCost: 500,
      unlocks: ['wing:history'],
    ),
    MergeCatalogMuseumStage(
      stage: 5,
      name: 'Grande Salão',
      coinCost: 900,
      unlocks: ['hall:grand'],
    ),
  ],
);

MergeMuseumState _ready({
  int stage = 1,
  int coins = 120,
  bool unlocking = false,
  bool unlockFailed = false,
}) {
  final now = DateTime(2026, 12, 12);
  return MergeMuseumState(
    status: MergeStatus.ready,
    catalog: _catalog,
    unlocking: unlocking,
    unlockFailed: unlockFailed,
    player: MergePlayerState(
      boardSnapshot: const {},
      energy: 62,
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

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Museum',
  name: 'Loading',
  type: MergeMuseumBody,
)
Widget mergeMuseumBodyLoading(BuildContext context) {
  return const MergeMuseumBody(state: MergeMuseumState(), onBack: _noop);
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Museum',
  name: 'Ready - can unlock',
  type: MergeMuseumBody,
)
Widget mergeMuseumBodyCanUnlock(BuildContext context) {
  return MergeMuseumBody(state: _ready(), onBack: _noop, onUnlock: _noop);
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Museum',
  name: 'Ready - not enough coins',
  type: MergeMuseumBody,
)
Widget mergeMuseumBodyNotEnoughCoins(BuildContext context) {
  return MergeMuseumBody(
    state: _ready(coins: 40),
    onBack: _noop,
    onUnlock: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Museum',
  name: 'Ready - unlocking',
  type: MergeMuseumBody,
)
Widget mergeMuseumBodyUnlocking(BuildContext context) {
  return MergeMuseumBody(
    state: _ready(unlocking: true),
    onBack: _noop,
    onUnlock: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Museum',
  name: 'Ready - unlock failed',
  type: MergeMuseumBody,
)
Widget mergeMuseumBodyUnlockFailed(BuildContext context) {
  return MergeMuseumBody(
    state: _ready(unlockFailed: true),
    onBack: _noop,
    onUnlock: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Museum',
  name: 'Ready - complete',
  type: MergeMuseumBody,
)
Widget mergeMuseumBodyComplete(BuildContext context) {
  return MergeMuseumBody(
    state: _ready(stage: 5, coins: 1200),
    onBack: _noop,
    onUnlock: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Museum',
  name: 'Error',
  type: MergeMuseumBody,
)
Widget mergeMuseumBodyError(BuildContext context) {
  return const MergeMuseumBody(
    state: MergeMuseumState(status: MergeStatus.error),
    onBack: _noop,
    onRetry: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Museum',
  name: 'Offline',
  type: MergeMuseumBody,
)
Widget mergeMuseumBodyOffline(BuildContext context) {
  return const MergeMuseumBody(
    state: MergeMuseumState(status: MergeStatus.offline),
    onBack: _noop,
    onRetry: _noop,
  );
}
