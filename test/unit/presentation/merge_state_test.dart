import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

const _catalog = MergeCatalog(
  items: [
    MergeCatalogItem(
      id: 'r2',
      generator: 'easel',
      chain: 'renaissance',
      level: 2,
      name: 'Esboço',
      creatorOrPeriod: '',
      curiosity: '',
    ),
  ],
  orders: [
    MergeCatalogOrder(
      id: 'o1',
      slug: 'o1',
      character: 'Marina',
      text: 'Duas peças.',
      requiredItems: [
        MergeItemRef(chain: 'renaissance', level: 2),
        MergeItemRef(chain: 'renaissance', level: 2),
        MergeItemRef(chain: 'europe', level: 1),
      ],
      coinReward: 40,
      minMuseumStage: 1,
    ),
    MergeCatalogOrder(
      id: 'o2',
      slug: 'o2',
      character: 'Otto',
      text: 'Uma peça.',
      requiredItems: [MergeItemRef(chain: 'europe', level: 3)],
      coinReward: 10,
      minMuseumStage: 1,
    ),
  ],
  museumStages: [],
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
  Map<int, (String, int)> items = const {},
  int energy = 10,
  List<String> unlocks = const ['generator:easel'],
  List<MergePlayerOrder>? orders,
}) {
  final now = DateTime.utc(2026, 12, 12);
  return MergeState(
    status: MergeStatus.ready,
    catalog: _catalog,
    player: MergePlayerState(
      boardSnapshot: _snapshot(items),
      energy: energy,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: 5,
      museumStage: 1,
      unlocks: unlocks,
      orders:
          orders ??
          [
            MergePlayerOrder(
              orderId: 'o1',
              status: MergeOrderStatus.active,
              assignedAt: now,
            ),
            MergePlayerOrder(
              orderId: 'o2',
              status: MergeOrderStatus.delivered,
              assignedAt: now,
              deliveredAt: now,
            ),
            MergePlayerOrder(
              orderId: 'gone',
              status: MergeOrderStatus.active,
              assignedAt: now,
            ),
          ],
      discoveries: const [],
      serverTime: now,
    ),
  );
}

void main() {
  group('status', () {
    test('a new state is loading and not ready', () {
      const state = MergeState();

      expect(state.isLoading, isTrue);
      expect(state.isReady, isFalse);
      expect(state.canSpawn, isFalse);
      expect(state.board, MergeBoard.empty());
      expect(state.orderCards, isEmpty);
    });

    test('ready without data is not ready', () {
      expect(const MergeState(status: MergeStatus.ready).isReady, isFalse);
    });

    test('error and offline are reported', () {
      expect(const MergeState(status: MergeStatus.error).isError, isTrue);
      expect(const MergeState(status: MergeStatus.offline).isOffline, isTrue);
    });
  });

  group('canSpawn', () {
    test('needs energy and a free cell', () {
      expect(_ready().canSpawn, isTrue);
      expect(_ready(energy: 0).canSpawn, isFalse);
      expect(_ready(energy: 0).energyEmpty, isTrue);
    });

    test('is off when the board is full', () {
      final full = _ready(
        items: {for (var i = 0; i < MergeBoard.cellCount; i++) i: ('europe', 1)},
      );

      expect(full.boardFull, isTrue);
      expect(full.canSpawn, isFalse);
    });

    test('energy above the cap still spawns', () {
      expect(_ready(energy: 130).canSpawn, isTrue);
    });
  });

  group('generatorSlots', () {
    test('follow the unlocks of the museum', () {
      final first = _ready().generatorSlots;
      final both = _ready(
        unlocks: const ['generator:easel', 'generator:globe'],
      ).generatorSlots;

      expect(first.map((s) => s.unlocked), [true, false]);
      expect(both.map((s) => s.unlocked), [true, true]);
    });
  });

  group('orderCards', () {
    test('lists only open orders the catalog knows', () {
      final cards = _ready().orderCards;

      expect(cards.map((c) => c.id), ['o1']);
      expect(cards.single.character, 'Marina');
      expect(cards.single.coinReward, 40);
    });

    test('groups repeated items and counts what the board holds', () {
      final card = _ready(
        items: {
          0: ('renaissance', 2),
          1: ('renaissance', 2),
          2: ('renaissance', 2),
          3: ('europe', 5),
        },
      ).orderCards.single;

      final renaissance = card.requirements.firstWhere(
        (r) => r.chain == 'renaissance',
      );
      final europe = card.requirements.firstWhere((r) => r.chain == 'europe');
      expect(card.requirements, hasLength(2));
      expect(renaissance.need, 2);
      expect(renaissance.have, 3);
      expect(renaissance.done, isTrue);
      expect(europe.need, 1);
      expect(europe.have, 0);
      expect(card.isReady, isFalse);
    });

    test('an order is ready when the board holds every item', () {
      final card = _ready(
        items: {
          0: ('renaissance', 2),
          1: ('renaissance', 2),
          2: ('europe', 1),
        },
      ).orderCards.single;

      expect(card.isReady, isTrue);
    });
  });

  group('itemLabel', () {
    test('is the catalog name, or the chain for an unknown item', () {
      final state = _ready();

      expect(
        state.itemLabel(0, const MergeItem(chainId: 'renaissance', level: 2)),
        'Esboço',
      );
      expect(
        state.itemLabel(0, const MergeItem(chainId: 'europe', level: 1)),
        'europe',
      );
    });
  });
}
