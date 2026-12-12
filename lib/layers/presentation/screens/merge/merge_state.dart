import 'package:flutter/foundation.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_delivery.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_delivery_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_generator_dock.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_order_card.dart';

/// Where the screen is in loading the player's Merge state.
enum MergeStatus {
  /// First load in progress.
  loading,

  /// The first load failed and the connection looks fine.
  error,

  /// The first load failed because the device is offline. Merge needs a
  /// connection in the MVP.
  offline,

  /// The board, orders, energy and coins are known.
  ready,
}

@immutable
final class MergeState {
  const MergeState({
    this.status = MergeStatus.loading,
    this.player,
    this.catalog,
    this.delivery = const MergeDeliveryState(),
  });

  final MergeStatus status;

  /// Server state of the player. Null until the first load succeeds.
  final MergePlayerState? player;

  /// Orders and items. Null until the first load succeeds.
  final MergeCatalog? catalog;

  /// The order delivery under way, or its outcome.
  final MergeDeliveryState delivery;

  bool get isLoading => status == MergeStatus.loading;
  bool get isError => status == MergeStatus.error;
  bool get isOffline => status == MergeStatus.offline;

  /// Whether the board, orders and HUD can be drawn.
  bool get isReady =>
      status == MergeStatus.ready && player != null && catalog != null;

  /// The saved board; empty before the player's first save.
  MergeBoard get board {
    final current = player;
    if (current == null) return MergeBoard.empty();
    return MergeBoard.fromSnapshot(current.boardSnapshot);
  }

  int get energy => player?.energy ?? 0;
  int get energyMax => player?.energyMax ?? 0;
  int get coins => player?.coins ?? 0;

  bool get energyEmpty => energy <= 0;
  bool get boardFull => board.isFull;

  /// Whether a generator can spawn now: there is energy and a free cell.
  /// Whether a given generator is unlocked is in [generatorSlots].
  bool get canSpawn => isReady && !energyEmpty && !boardFull;

  /// The generators of the dock, unlocked by the museum stages reached.
  List<MergeGeneratorSlot> get generatorSlots {
    final unlocks = player?.unlocks ?? const <String>[];
    return [
      MergeGeneratorSlot(
        kind: MergeGeneratorKind.easel,
        unlocked: unlocks.contains('generator:easel'),
        unlockHint: mergeGeneratorEaselLockedHint,
      ),
      MergeGeneratorSlot(
        kind: MergeGeneratorKind.globe,
        unlocked: unlocks.contains('generator:globe'),
        unlockHint: mergeGeneratorGlobeLockedHint,
      ),
    ];
  }

  /// Name of the catalog item on the board, for screen readers. Falls back to
  /// the chain id when the catalog does not know the item.
  String itemLabel(int index, MergeItem item) =>
      catalog?.itemAt(chain: item.chainId, level: item.level)?.name ??
      item.chainId;

  /// The player's open orders, with how much of each item the board holds.
  /// Orders the catalog does not know are left out.
  List<MergeOrderCardUi> get orderCards {
    final current = player;
    final data = catalog;
    if (current == null || data == null) return const [];

    final onBoard = <MergeItem, int>{};
    for (final item in board.cells) {
      if (item != null) onBoard[item] = (onBoard[item] ?? 0) + 1;
    }

    final cards = <MergeOrderCardUi>[];
    for (final assigned in current.orders) {
      if (assigned.status != MergeOrderStatus.active) continue;
      final order = _orderById(data, assigned.orderId);
      if (order == null) continue;
      cards.add(_card(order, onBoard));
    }
    return cards;
  }

  /// Whether an order can be started now: the screen is ready and no other
  /// delivery is under way.
  bool get canDeliver => isReady && !delivery.isBusy;

  /// What delivering [orderId] takes from the board, or null when the order is
  /// not open, the catalog does not know it or the board lacks an item.
  MergeDeliveryPlan? deliveryPlanFor(String orderId) {
    final current = player;
    final data = catalog;
    if (current == null || data == null) return null;
    final open = current.orders.any(
      (o) => o.orderId == orderId && o.status == MergeOrderStatus.active,
    );
    if (!open) return null;
    final order = _orderById(data, orderId);
    if (order == null) return null;
    final after = MergeDelivery.takeItems(board, order.requiredItems);
    if (after == null) return null;
    return MergeDeliveryPlan(order: order, boardAfter: after);
  }

  static MergeCatalogOrder? _orderById(MergeCatalog data, String id) {
    for (final order in data.orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  static MergeOrderCardUi _card(
    MergeCatalogOrder order,
    Map<MergeItem, int> onBoard,
  ) {
    final needed = <MergeItemRef, int>{};
    for (final ref in order.requiredItems) {
      needed[ref] = (needed[ref] ?? 0) + 1;
    }
    return MergeOrderCardUi(
      id: order.id,
      character: order.character,
      text: order.text,
      coinReward: order.coinReward,
      requirements: [
        for (final entry in needed.entries)
          MergeOrderRequirement(
            chain: entry.key.chain,
            level: entry.key.level,
            have:
                onBoard[MergeItem(
                  chainId: entry.key.chain,
                  level: entry.key.level,
                )] ??
                0,
            need: entry.value,
          ),
      ],
    );
  }

  MergeState copyWith({
    MergeStatus? status,
    MergePlayerState? player,
    MergeCatalog? catalog,
    MergeDeliveryState? delivery,
  }) {
    return MergeState(
      status: status ?? this.status,
      player: player ?? this.player,
      catalog: catalog ?? this.catalog,
      delivery: delivery ?? this.delivery,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MergeState &&
      other.status == status &&
      identical(other.player, player) &&
      identical(other.catalog, catalog) &&
      other.delivery == delivery;

  @override
  int get hashCode => Object.hash(status, player, catalog, delivery);
}
