import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/data/mappers/merge_mapper.dart';
import 'package:lume/layers/data/models/merge_catalog_data.dart';
import 'package:lume/layers/data/models/merge_event_result_data.dart';
import 'package:lume/layers/data/models/merge_player_state_data.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';

void main() {
  group('MergeCatalogMapper', () {
    final data = MergeCatalogData(
      items: [
        const MergeItemData(
          id: 'item-1',
          generator: 'easel',
          chain: 'renaissance',
          level: 1,
          name: 'Carvão',
          creatorOrPeriod: 'Renascimento',
          curiosity: 'Fato.',
          detailImageRef: '  ',
          trailId: 3,
        ),
        const MergeItemData(
          id: 'item-2',
          generator: 'easel',
          chain: 'renaissance',
          level: 2,
          name: 'Esboço',
          creatorOrPeriod: 'Leonardo',
          curiosity: 'Fato 2.',
          detailImageRef: 'img/esboco.png',
        ),
      ],
      orders: [
        const MergeOrderData(
          id: 'order-1',
          slug: 'order-01',
          character: 'Luminho',
          orderText: 'Traga um esboço.',
          requiredItems: [MergeItemRefData(chain: 'renaissance', level: 2)],
          coinReward: 10,
          minMuseumStage: 2,
        ),
      ],
      museumStages: [
        const MergeMuseumStageData(
          stage: 1,
          name: 'Galeria',
          coinCost: 0,
          unlocks: ['generator:easel'],
        ),
      ],
    );

    test('maps items, orders and museum stages', () {
      final catalog = MergeCatalogMapper.toDomain(data);

      expect(catalog.items, hasLength(2));
      expect(catalog.items.first.trailId, 3);
      expect(catalog.items.first.name, 'Carvão');
      expect(catalog.orders.single.text, 'Traga um esboço.');
      expect(catalog.orders.single.minMuseumStage, 2);
      expect(catalog.orders.single.requiredItems.single.chain, 'renaissance');
      expect(catalog.museumStages.single.unlocks, ['generator:easel']);
    });

    test('blank detail image refs become null', () {
      final catalog = MergeCatalogMapper.toDomain(data);

      expect(catalog.items.first.detailImageRef, isNull);
      expect(catalog.items.last.detailImageRef, 'img/esboco.png');
    });

    test('looks items up by id and by chain and level', () {
      final catalog = MergeCatalogMapper.toDomain(data);

      expect(catalog.itemById('item-2')?.name, 'Esboço');
      expect(catalog.itemById('missing'), isNull);
      expect(catalog.itemAt(chain: 'renaissance', level: 1)?.id, 'item-1');
      expect(catalog.itemAt(chain: 'renaissance', level: 8), isNull);
    });

    test('survives a JSON round trip, as the cache stores it', () {
      final restored = MergeCatalogData.fromJson(
        jsonDecode(jsonEncode(data.toJson())) as Map<String, dynamic>,
      );

      expect(restored.items.last.detailImageRef, 'img/esboco.png');
      expect(restored.orders.single.requiredItems.single.level, 2);
      expect(restored.museumStages.single.name, 'Galeria');
    });
  });

  group('MergePlayerStateMapper', () {
    MergePlayerStateData data({String status = 'delivered'}) {
      return MergePlayerStateData.fromJson({
        'board_snapshot': {'version': 1, 'cells': []},
        'energy': 12,
        'energy_max': 100,
        'energy_updated_at': '2026-12-12T09:00:00+00:00',
        'energy_regen_seconds': 300,
        'coins': 40,
        'museum_stage': 3,
        'unlocks': ['generator:easel', 'generator:globe', 'wing:painting'],
        'energy_granted_today': ['learning:card_read'],
        'orders': [
          {
            'order_id': 'order-1',
            'status': status,
            'assigned_at': '2026-12-12T08:00:00+00:00',
            'delivered_at': '2026-12-12T08:45:00+00:00',
          },
        ],
        'discoveries': [
          {'item_id': 'item-1', 'discovered_at': '2026-12-12T08:30:00+00:00'},
          {'item_id': 'item-2', 'discovered_at': '2026-12-12T08:31:00+00:00'},
        ],
        'server_time': '2026-12-12T09:10:00+00:00',
      });
    }

    test('maps every field', () {
      final state = MergePlayerStateMapper.toDomain(data());

      expect(state.energy, 12);
      expect(state.energyMax, 100);
      expect(state.energyUpdatedAt, DateTime.utc(2026, 12, 12, 9));
      expect(state.energyRegenSeconds, 300);
      expect(state.coins, 40);
      expect(state.energyGrantedToday, ['learning:card_read']);
      expect(state.museumStage, 3);
      expect(state.unlocks, [
        'generator:easel',
        'generator:globe',
        'wing:painting',
      ]);
      expect(state.serverTime, DateTime.utc(2026, 12, 12, 9, 10));
      expect(state.orders.single.status, MergeOrderStatus.delivered);
      expect(
        state.orders.single.deliveredAt,
        DateTime.utc(2026, 12, 12, 8, 45),
      );
      expect(state.discoveredItemIds, {'item-1', 'item-2'});
    });

    test('reads a state without unlocks as having none', () {
      final state = MergePlayerStateMapper.toDomain(
        MergePlayerStateData.fromJson({
          'energy': 1,
          'energy_max': 100,
          'energy_updated_at': '2026-12-12T09:00:00+00:00',
          'server_time': '2026-12-12T09:10:00+00:00',
        }),
      );

      expect(state.unlocks, isEmpty);
    });

    test('reads an unknown order status as active', () {
      final state = MergePlayerStateMapper.toDomain(data(status: 'expired'));

      expect(state.orders.single.status, MergeOrderStatus.active);
    });

    test('hasSavedBoard is false for a new player', () {
      final fresh = MergePlayerStateData.fromJson({
        'energy': 100,
        'energy_max': 100,
        'energy_updated_at': '2026-12-12T09:00:00+00:00',
        'server_time': '2026-12-12T09:00:00+00:00',
      });

      final state = MergePlayerStateMapper.toDomain(fresh);

      expect(state.hasSavedBoard, isFalse);
      expect(state.boardSnapshot, isEmpty);
      expect(state.coins, 0);
      expect(state.museumStage, 1);
      expect(state.orders, isEmpty);
      expect(state.discoveries, isEmpty);
      expect(MergePlayerStateMapper.toDomain(data()).hasSavedBoard, isTrue);
    });

    test('the mapped board snapshot is read-only', () {
      final state = MergePlayerStateMapper.toDomain(data());

      expect(() => state.boardSnapshot['x'] = 1, throwsUnsupportedError);
    });
  });

  group('MergeEventResultMapper', () {
    test('maps saved and new discoveries', () {
      final result = MergeEventResultMapper.toDomain(
        MergeEventResultData.fromJson({
          'saved': true,
          'new_discovery_item_ids': ['item-1'],
          'extra': 'ignored',
        }),
      );

      expect(result.saved, isTrue);
      expect(result.newDiscoveryItemIds, ['item-1']);
    });

    test('maps a spawned item and the energy left', () {
      final result = MergeEventResultMapper.toDomain(
        MergeEventResultData.fromJson({
          'spawned': true,
          'item': {'item_id': 'i1', 'chain': 'europe', 'level': 1},
          'energy': 9,
        }),
      );

      expect(result.spawned, isTrue);
      expect(result.spawnedItem, const MergeItem(chainId: 'europe', level: 1));
      expect(result.energy, 9);
      expect(result.rejectionReason, isNull);
    });

    test('maps a rejected spawn', () {
      final result = MergeEventResultMapper.toDomain(
        MergeEventResultData.fromJson({
          'spawned': false,
          'reason': 'no_energy',
          'energy': 0,
        }),
      );

      expect(result.spawned, isFalse);
      expect(result.spawnedItem, isNull);
      expect(result.rejectionReason, 'no_energy');
      expect(result.energy, 0);
    });

    test('drops a spawned item with a level out of range', () {
      final result = MergeEventResultMapper.toDomain(
        MergeEventResultData.fromJson({
          'spawned': true,
          'item': {'item_id': 'i1', 'chain': 'europe', 'level': 9},
        }),
      );

      expect(result.spawnedItem, isNull);
    });

    test('defaults to not saved with no discoveries', () {
      final result = MergeEventResultMapper.toDomain(
        MergeEventResultData.fromJson(const {}),
      );

      expect(result.saved, isFalse);
      expect(result.newDiscoveryItemIds, isEmpty);
      expect(result.delivered, isFalse);
      expect(result.coinsAwarded, 0);
      expect(result.newOrderIds, isEmpty);
    });

    test('maps an order delivery', () {
      final result = MergeEventResultMapper.toDomain(
        MergeEventResultData.fromJson({
          'delivered': true,
          'order_id': 'o1',
          'coins_awarded': 40,
          'coins': 140,
          'new_order_ids': ['o4'],
        }),
      );

      expect(result.delivered, isTrue);
      expect(result.orderId, 'o1');
      expect(result.coinsAwarded, 40);
      expect(result.coins, 140);
      expect(result.newOrderIds, ['o4']);
    });
  });
}
