import 'package:lume/layers/data/models/merge_catalog_data.dart';
import 'package:lume/layers/data/models/merge_event_result_data.dart';
import 'package:lume/layers/data/models/merge_player_state_data.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';

abstract final class MergeCatalogMapper {
  const MergeCatalogMapper._();

  static MergeCatalog toDomain(MergeCatalogData data) {
    return MergeCatalog(
      items: [for (final item in data.items) _item(item)],
      orders: [for (final order in data.orders) _order(order)],
      museumStages: [for (final stage in data.museumStages) _stage(stage)],
    );
  }

  static MergeCatalogItem _item(MergeItemData data) {
    final image = data.detailImageRef?.trim();
    return MergeCatalogItem(
      id: data.id,
      generator: data.generator,
      chain: data.chain,
      level: data.level,
      name: data.name,
      creatorOrPeriod: data.creatorOrPeriod,
      curiosity: data.curiosity,
      detailImageRef: image == null || image.isEmpty ? null : image,
      trailId: data.trailId,
      submoduleId: data.submoduleId,
    );
  }

  static MergeCatalogOrder _order(MergeOrderData data) {
    return MergeCatalogOrder(
      id: data.id,
      slug: data.slug,
      character: data.character,
      text: data.orderText,
      requiredItems: [
        for (final item in data.requiredItems)
          MergeItemRef(chain: item.chain, level: item.level),
      ],
      coinReward: data.coinReward,
      minMuseumStage: data.minMuseumStage,
    );
  }

  static MergeCatalogMuseumStage _stage(MergeMuseumStageData data) {
    return MergeCatalogMuseumStage(
      stage: data.stage,
      name: data.name,
      coinCost: data.coinCost,
      unlocks: List.unmodifiable(data.unlocks),
    );
  }
}

abstract final class MergePlayerStateMapper {
  const MergePlayerStateMapper._();

  static MergePlayerState toDomain(MergePlayerStateData data) {
    return MergePlayerState(
      boardSnapshot: Map<String, Object?>.unmodifiable(data.boardSnapshot),
      energy: data.energy,
      energyMax: data.energyMax,
      energyUpdatedAt: data.energyUpdatedAt,
      energyRegenSeconds: data.energyRegenSeconds,
      coins: data.coins,
      museumStage: data.museumStage,
      unlocks: List.unmodifiable(data.unlocks),
      energyGrantedToday: List.unmodifiable(data.energyGrantedToday),
      orders: [
        for (final order in data.orders)
          MergePlayerOrder(
            orderId: order.orderId,
            status: _status(order.status),
            assignedAt: order.assignedAt,
            deliveredAt: order.deliveredAt,
          ),
      ],
      discoveries: [
        for (final discovery in data.discoveries)
          MergeDiscovery(
            itemId: discovery.itemId,
            discoveredAt: discovery.discoveredAt,
          ),
      ],
      serverTime: data.serverTime,
    );
  }

  /// Unknown statuses read as active, so a newer backend never hides an order.
  static MergeOrderStatus _status(String value) {
    return switch (value) {
      'delivered' => MergeOrderStatus.delivered,
      _ => MergeOrderStatus.active,
    };
  }
}

abstract final class MergeEventResultMapper {
  const MergeEventResultMapper._();

  static MergeEventResult toDomain(MergeEventResultData data) {
    return MergeEventResult(
      saved: data.saved,
      newDiscoveryItemIds: List.unmodifiable(data.newDiscoveryItemIds),
      delivered: data.delivered,
      orderId: data.orderId,
      coinsAwarded: data.coinsAwarded,
      coins: data.coins,
      newOrderIds: List.unmodifiable(data.newOrderIds),
      spawned: data.spawned,
      spawnedItem: _spawnedItem(data.item),
      rejectionReason: data.reason,
      energy: data.energy,
    );
  }

  /// A spawned item outside the valid levels is dropped instead of thrown, so
  /// a bad answer reads as a failed spawn.
  static MergeItem? _spawnedItem(MergeSpawnedItemData? data) {
    if (data == null || data.chain.isEmpty) return null;
    if (data.level < MergeItem.minLevel || data.level > MergeItem.maxLevel) {
      return null;
    }
    return MergeItem(chainId: data.chain, level: data.level);
  }
}
