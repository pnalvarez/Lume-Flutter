import 'package:flutter/material.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

void _noop() {}

const _chains = ['renaissance', 'impressionism', 'europe', 'americas'];

final _catalog = MergeCatalog(
  items: [
    for (final chain in _chains)
      for (var level = 1; level <= 8; level++)
        MergeCatalogItem(
          id: '$chain-$level',
          generator: chain == 'renaissance' || chain == 'impressionism'
              ? 'easel'
              : 'globe',
          chain: chain,
          level: level,
          name: 'Peça $level de $chain',
          creatorOrPeriod: '',
          curiosity: '',
        ),
  ],
  orders: const [
    MergeCatalogOrder(
      id: 'order-1',
      slug: 'order-1',
      character: 'Marina',
      text: 'Preciso de duas peças para a nova sala.',
      requiredItems: [
        MergeItemRef(chain: 'renaissance', level: 2),
        MergeItemRef(chain: 'renaissance', level: 2),
      ],
      coinReward: 40,
      minMuseumStage: 1,
    ),
    MergeCatalogOrder(
      id: 'order-2',
      slug: 'order-2',
      character: 'Otto',
      text: 'Uma peça para a vitrine do mapa.',
      requiredItems: [MergeItemRef(chain: 'europe', level: 3)],
      coinReward: 60,
      minMuseumStage: 1,
    ),
  ],
  museumStages: const [],
);

Map<String, Object?> _snapshot(Map<int, (String, int)> items) => {
  'version': 1,
  'cells': [
    for (var i = 0; i < MergeBoard.cellCount; i++)
      items.containsKey(i)
          ? {'chain': items[i]!.$1, 'level': items[i]!.$2}
          : null,
  ],
};

MergeState _ready({
  int energy = 62,
  int coins = 120,
  Map<int, (String, int)>? items,
  List<String> unlocks = const ['generator:easel'],
  bool withOrders = true,
  int? selectedIndex,
  MergeFeedback? feedback,
}) {
  final now = DateTime(2026, 12, 12);
  return MergeState(
    status: MergeStatus.ready,
    selectedIndex: selectedIndex,
    feedback: feedback,
    catalog: _catalog,
    player: MergePlayerState(
      boardSnapshot: _snapshot(
        items ??
            const {
              3: ('renaissance', 2),
              10: ('renaissance', 2),
              11: ('europe', 1),
              24: ('impressionism', 4),
              31: ('americas', 3),
              45: ('europe', 3),
            },
      ),
      energy: energy,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: coins,
      museumStage: 1,
      unlocks: unlocks,
      orders: withOrders
          ? [
              MergePlayerOrder(
                orderId: 'order-1',
                status: MergeOrderStatus.active,
                assignedAt: now,
              ),
              MergePlayerOrder(
                orderId: 'order-2',
                status: MergeOrderStatus.active,
                assignedAt: now,
              ),
            ]
          : const [],
      discoveries: const [],
      serverTime: now,
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Loading',
  type: MergeBody,
)
Widget mergeBodyLoading(BuildContext context) {
  return const MergeBody(state: MergeState(), onBack: _noop);
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Ready',
  type: MergeBody,
)
Widget mergeBodyReady(BuildContext context) {
  return MergeBody(state: _ready(), onBack: _noop);
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Ready - new player',
  type: MergeBody,
)
Widget mergeBodyReadyNewPlayer(BuildContext context) {
  return MergeBody(
    state: _ready(energy: 100, coins: 0, items: const {}, withOrders: false),
    onBack: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Ready - no energy',
  type: MergeBody,
)
Widget mergeBodyReadyNoEnergy(BuildContext context) {
  return MergeBody(state: _ready(energy: 0), onBack: _noop);
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Ready - board full',
  type: MergeBody,
)
Widget mergeBodyReadyBoardFull(BuildContext context) {
  return MergeBody(
    state: _ready(
      unlocks: const ['generator:easel', 'generator:globe'],
      items: {
        for (var i = 0; i < MergeBoard.cellCount; i++)
          i: (_chains[i % _chains.length], 1 + (i * 3) % 8),
      },
    ),
    onBack: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Ready - item selected',
  type: MergeBody,
)
Widget mergeBodyReadyItemSelected(BuildContext context) {
  // Cells 3 and 10 hold the same item, so picking one marks the other.
  return MergeBody(
    state: _ready(selectedIndex: 3),
    onBack: _noop,
    onCellTap: (_) {},
    onDrop: (_, _) {},
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Ready - no energy message',
  type: MergeBody,
)
Widget mergeBodyReadyNoEnergyMessage(BuildContext context) {
  return MergeBody(
    state: _ready(energy: 0, feedback: MergeFeedback.noEnergy),
    onBack: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Ready - board full message',
  type: MergeBody,
)
Widget mergeBodyReadyBoardFullMessage(BuildContext context) {
  return MergeBody(
    state: _ready(
      feedback: MergeFeedback.boardFull,
      unlocks: const ['generator:easel', 'generator:globe'],
      items: {
        for (var i = 0; i < MergeBoard.cellCount; i++)
          i: (_chains[i % _chains.length], 1 + (i * 3) % 8),
      },
    ),
    onBack: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Ready - spawn failed message',
  type: MergeBody,
)
Widget mergeBodyReadySpawnFailedMessage(BuildContext context) {
  return MergeBody(
    state: _ready(feedback: MergeFeedback.spawnFailed),
    onBack: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Error',
  type: MergeBody,
)
Widget mergeBodyError(BuildContext context) {
  return const MergeBody(
    state: MergeState(status: MergeStatus.error),
    onBack: _noop,
    onRetry: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Offline',
  type: MergeBody,
)
Widget mergeBodyOffline(BuildContext context) {
  return const MergeBody(
    state: MergeState(status: MergeStatus.offline),
    onBack: _noop,
    onRetry: _noop,
  );
}
