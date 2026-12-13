import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

MergeCatalogItem _item(
  String chain,
  int level, {
  String? detailImageRef,
  int? trailId,
  int? submoduleId,
}) => MergeCatalogItem(
  id: '$chain-$level',
  generator: 'easel',
  chain: chain,
  level: level,
  name: 'Item $chain $level',
  creatorOrPeriod: 'Período',
  curiosity: 'Curiosidade',
  detailImageRef: detailImageRef,
  trailId: trailId,
  submoduleId: submoduleId,
);

final _catalog = MergeCatalog(
  items: [
    // Out of order on purpose: collections and slots are sorted by the state.
    _item('impressionism', 2),
    _item('renaissance', 3, trailId: 7, submoduleId: 9),
    _item('renaissance', 1, detailImageRef: 'https://img.test/r1.png'),
    _item('renaissance', 2, detailImageRef: 'storage/r2.png'),
    _item('impressionism', 1),
    _item('unknown-chain', 1),
  ],
  orders: const [],
  museumStages: const [],
);

MergeAlbumState _state({
  Set<String> found = const {},
  MergeStatus status = MergeStatus.ready,
  String? openedItemId,
}) {
  final now = DateTime.utc(2026, 12, 13);
  return MergeAlbumState(
    status: status,
    catalog: _catalog,
    openedItemId: openedItemId,
    player: MergePlayerState(
      boardSnapshot: const {},
      energy: 10,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: 0,
      museumStage: 1,
      orders: const [],
      discoveries: [
        for (final id in found) MergeDiscovery(itemId: id, discoveredAt: now),
      ],
      serverTime: now,
    ),
  );
}

void main() {
  test('collections follow the album order and skip unknown chains', () {
    final collections = _state().collections;

    expect(collections.map((c) => c.chain), ['renaissance', 'impressionism']);
    expect(collections.first.title, mergeAlbumCollectionRenaissance);
    expect(collections.last.title, mergeAlbumCollectionImpressionism);
  });

  test('slots of a collection are sorted by level', () {
    final renaissance = _state().collections.first;

    expect(renaissance.slots.map((s) => s.level), [1, 2, 3]);
  });

  test('a slot is found only for items the player discovered', () {
    final state = _state(found: {'renaissance-1', 'renaissance-3'});
    final renaissance = state.collections.first;

    expect(renaissance.slots.map((s) => s.isFound), [true, false, true]);
    expect(renaissance.foundCount, 2);
    expect(renaissance.total, 3);
    expect(renaissance.progressLabel, '2/3');
    expect(renaissance.progress, closeTo(2 / 3, 1e-9));
    expect(renaissance.isComplete, isFalse);
  });

  test('a collection with every item found is complete', () {
    final state = _state(found: {'impressionism-1', 'impressionism-2'});

    expect(state.collections.last.isComplete, isTrue);
    expect(state.collections.last.progress, 1);
  });

  test('the totals count the shown collections only', () {
    final state = _state(found: {'renaissance-1', 'unknown-chain-1'});

    expect(state.foundCount, 1);
    expect(state.totalCount, 5);
    expect(state.progressLabel, '1/5');
    expect(state.progress, closeTo(1 / 5, 1e-9));
  });

  test('nothing found leaves no progress', () {
    final state = _state();

    expect(state.foundCount, 0);
    expect(state.progress, 0);
    expect(state.isEmpty, isFalse);
  });

  test('a ready album without catalog items is empty', () {
    final state = MergeAlbumState(
      status: MergeStatus.ready,
      catalog: const MergeCatalog(items: [], orders: [], museumStages: []),
      player: _state().player,
    );

    expect(state.isEmpty, isTrue);
    expect(state.progress, 0);
  });

  test('only a found item can be opened', () {
    final state = _state(found: {'renaissance-1'});

    expect(state.canOpen('renaissance-1'), isTrue);
    expect(state.canOpen('renaissance-2'), isFalse);
    expect(state.canOpen('missing'), isFalse);
  });

  test('the opened item carries its catalog data', () {
    final state = _state(
      found: {'renaissance-3'},
      openedItemId: 'renaissance-3',
    );

    final item = state.openedItem!;
    expect(item.name, 'Item renaissance 3');
    expect(item.trailId, 7);
    expect(item.submoduleId, 9);
    expect(item.canLearnMore, isTrue);
    expect(item.hasDetailImage, isFalse);
  });

  test('only an http detail image is used', () {
    final http = _state(
      found: {'renaissance-1'},
      openedItemId: 'renaissance-1',
    ).openedItem!;
    final storageRef = _state(
      found: {'renaissance-2'},
      openedItemId: 'renaissance-2',
    ).openedItem!;

    expect(http.detailImageUrl, 'https://img.test/r1.png');
    expect(storageRef.detailImageUrl, isNull);
    expect(storageRef.canLearnMore, isFalse);
  });

  test('an item not found yet has no view even if it was set', () {
    final state = _state(openedItemId: 'renaissance-1');

    expect(state.openedItem, isNull);
  });

  test('copyWith clears the opened item on request', () {
    final open = _state(
      found: {'renaissance-1'},
      openedItemId: 'renaissance-1',
    );

    expect(open.copyWith(clearOpenedItem: true).openedItemId, isNull);
    expect(open.copyWith().openedItemId, 'renaissance-1');
  });
}
