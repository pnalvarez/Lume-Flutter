import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_body.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_discovery_dialog.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

void _noop() {}

void _noopItem(String _) {}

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
          name: 'Item $level',
          creatorOrPeriod: 'Período $level',
          curiosity: 'Uma curiosidade sobre o item $level.',
          trailId: level.isEven ? 1 : null,
        ),
  ],
  orders: const [],
  museumStages: const [],
);

MergeAlbumState _ready(Set<String> found) {
  final now = DateTime(2026, 12, 13);
  return MergeAlbumState(
    status: MergeStatus.ready,
    catalog: _catalog,
    player: MergePlayerState(
      boardSnapshot: const {},
      energy: 62,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: 120,
      museumStage: 1,
      orders: const [],
      discoveries: [
        for (final id in found) MergeDiscovery(itemId: id, discoveredAt: now),
      ],
      serverTime: now,
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Album',
  name: 'Loading',
  type: MergeAlbumBody,
)
Widget mergeAlbumBodyLoading(BuildContext context) {
  return const MergeAlbumBody(state: MergeAlbumState(), onBack: _noop);
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Album',
  name: 'Nothing found yet',
  type: MergeAlbumBody,
)
Widget mergeAlbumBodyNothingFound(BuildContext context) {
  return MergeAlbumBody(
    state: _ready({}),
    onBack: _noop,
    onItemTap: _noopItem,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Album',
  name: 'In progress',
  type: MergeAlbumBody,
)
Widget mergeAlbumBodyInProgress(BuildContext context) {
  return MergeAlbumBody(
    state: _ready({
      'renaissance-1',
      'renaissance-2',
      'renaissance-3',
      'impressionism-1',
      'impressionism-2',
      'impressionism-3',
      'impressionism-4',
      'impressionism-5',
      'europe-1',
    }),
    onBack: _noop,
    onItemTap: _noopItem,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Album',
  name: 'Complete',
  type: MergeAlbumBody,
)
Widget mergeAlbumBodyComplete(BuildContext context) {
  return MergeAlbumBody(
    state: _ready({for (final item in _catalog.items) item.id}),
    onBack: _noop,
    onItemTap: _noopItem,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Album',
  name: 'No collections',
  type: MergeAlbumBody,
)
Widget mergeAlbumBodyEmpty(BuildContext context) {
  final ready = _ready({});
  return MergeAlbumBody(
    state: MergeAlbumState(
      status: MergeStatus.ready,
      player: ready.player,
      catalog: const MergeCatalog(items: [], orders: [], museumStages: []),
    ),
    onBack: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Album',
  name: 'Error',
  type: MergeAlbumBody,
)
Widget mergeAlbumBodyError(BuildContext context) {
  return const MergeAlbumBody(
    state: MergeAlbumState(status: MergeStatus.error),
    onBack: _noop,
    onRetry: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Album',
  name: 'Offline',
  type: MergeAlbumBody,
)
Widget mergeAlbumBodyOffline(BuildContext context) {
  return const MergeAlbumBody(
    state: MergeAlbumState(status: MergeStatus.offline),
    onBack: _noop,
    onRetry: _noop,
  );
}

const _openedWithTrail = MergeDiscoveryUi(
  itemId: 'renaissance-4',
  chain: 'renaissance',
  level: 4,
  name: 'Pincel',
  creatorOrPeriod: 'Renascimento italiano, séc. XV',
  curiosity:
      'Os pincéis eram feitos à mão, com pelos de animais presos a um cabo '
      'de madeira.',
  trailId: 1,
  submoduleId: 2,
);

const _openedWithoutTrail = MergeDiscoveryUi(
  itemId: 'europe-3',
  chain: 'europe',
  level: 3,
  name: 'Coliseu',
  creatorOrPeriod: 'Roma antiga',
  curiosity: 'Podia receber cerca de cinquenta mil espectadores.',
);

Widget _itemHost(MergeDiscoveryUi item) {
  return Scaffold(
    body: Center(
      child: MergeDiscoveryDialog(
        discovery: item,
        showBanner: false,
        closeLabel: mergeAlbumItemClose,
        onLearnMore: _noop,
        onClose: _noop,
      ),
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Album item',
  name: 'With related trail',
  type: MergeDiscoveryDialog,
)
Widget mergeAlbumItemWithTrail(BuildContext context) {
  return _itemHost(_openedWithTrail);
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge Album item',
  name: 'No related trail',
  type: MergeDiscoveryDialog,
)
Widget mergeAlbumItemWithoutTrail(BuildContext context) {
  return _itemHost(_openedWithoutTrail);
}
