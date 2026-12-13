import 'package:flutter/foundation.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_delivery.dart';
import 'package:lume/layers/domain/models/merge/merge_engine.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_delivery_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_discovery_dialog.dart';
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

/// A short message about the last tap on the board.
enum MergeFeedback { boardFull, noEnergy, generatorLocked, spawnFailed }

const Object _keep = Object();

@immutable
final class MergeState {
  const MergeState({
    this.status = MergeStatus.loading,
    this.player,
    this.catalog,
    this.delivery = const MergeDeliveryState(),
    this.discoveryQueue = const [],
    this.localBoard,
    this.selectedIndex,
    this.feedback,
    this.energyOverride,
    this.spawning = false,
  });

  final MergeStatus status;

  /// Server state of the player. Null until the first load succeeds.
  final MergePlayerState? player;

  /// Orders and items. Null until the first load succeeds.
  final MergeCatalog? catalog;

  /// The order delivery under way, or its outcome.
  final MergeDeliveryState delivery;

  /// Ids of the catalog items whose new discovery modal is waiting, first
  /// one on screen.
  final List<String> discoveryQueue;

  /// The board as the player left it on this screen, ahead of the saved one.
  /// Null until the first move; then it wins over the saved snapshot.
  final MergeBoard? localBoard;

  /// Cell the player picked, if any.
  final int? selectedIndex;

  /// Message about the last tap, if any.
  final MergeFeedback? feedback;

  /// Energy the server reported after the last spawn, until the next player
  /// update arrives.
  final int? energyOverride;

  /// A spawn is waiting for the server.
  final bool spawning;

  bool get isLoading => status == MergeStatus.loading;
  bool get isError => status == MergeStatus.error;
  bool get isOffline => status == MergeStatus.offline;

  /// Whether the board, orders and HUD can be drawn.
  bool get isReady =>
      status == MergeStatus.ready && player != null && catalog != null;

  /// The board to draw: the local one once the player moved, else the saved
  /// one; empty before the player's first save.
  MergeBoard get board {
    final local = localBoard;
    if (local != null) return local;
    final current = player;
    if (current == null) return MergeBoard.empty();
    return MergeBoard.fromSnapshot(current.boardSnapshot);
  }

  int get energy => energyOverride ?? player?.energy ?? 0;
  int get energyMax => player?.energyMax ?? 0;
  int get coins => player?.coins ?? 0;

  bool get energyEmpty => energy <= 0;
  bool get boardFull => board.isFull;

  /// Whether a generator can spawn now: there is energy and a free cell.
  /// Whether a given generator is unlocked is in [generatorSlots].
  bool get canSpawn => isReady && !energyEmpty && !boardFull;

  /// Cells the picked item can merge with. Empty when nothing is picked.
  Set<int> get mergeReadyIndexes {
    final from = selectedIndex;
    if (from == null) return const {};
    final current = board;
    return {
      for (var i = 0; i < MergeBoard.cellCount; i++)
        if (MergeEngine.canMerge(current, from: from, to: i)) i,
    };
  }

  /// Copy for [feedback], or null when there is none.
  String? get feedbackMessage => switch (feedback) {
    MergeFeedback.boardFull => mergeFeedbackBoardFull,
    MergeFeedback.noEnergy => mergeFeedbackNoEnergy,
    MergeFeedback.generatorLocked => mergeFeedbackGeneratorLocked,
    MergeFeedback.spawnFailed => mergeFeedbackSpawnFailed,
    null => null,
  };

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

  /// The discovery the modal shows now, or null when none is waiting or the
  /// catalog does not know the item.
  MergeDiscoveryUi? get currentDiscovery {
    final data = catalog;
    if (data == null || discoveryQueue.isEmpty) return null;
    final item = data.itemById(discoveryQueue.first);
    if (item == null) return null;
    final image = item.detailImageRef;
    return MergeDiscoveryUi(
      itemId: item.id,
      chain: item.chain,
      level: item.level,
      name: item.name,
      creatorOrPeriod: item.creatorOrPeriod,
      curiosity: item.curiosity,
      detailImageUrl: image != null && image.startsWith('http') ? image : null,
      trailId: item.trailId,
      submoduleId: item.submoduleId,
    );
  }

  /// A copy with the given fields replaced. [selectedIndex], [feedback] and
  /// [energyOverride] can be set to null to clear them.
  MergeState copyWith({
    MergeStatus? status,
    MergePlayerState? player,
    MergeCatalog? catalog,
    MergeDeliveryState? delivery,
    List<String>? discoveryQueue,
    MergeBoard? localBoard,
    Object? selectedIndex = _keep,
    Object? feedback = _keep,
    Object? energyOverride = _keep,
    bool? spawning,
  }) {
    return MergeState(
      status: status ?? this.status,
      player: player ?? this.player,
      catalog: catalog ?? this.catalog,
      delivery: delivery ?? this.delivery,
      discoveryQueue: discoveryQueue ?? this.discoveryQueue,
      localBoard: localBoard ?? this.localBoard,
      selectedIndex: identical(selectedIndex, _keep)
          ? this.selectedIndex
          : selectedIndex as int?,
      feedback: identical(feedback, _keep)
          ? this.feedback
          : feedback as MergeFeedback?,
      energyOverride: identical(energyOverride, _keep)
          ? this.energyOverride
          : energyOverride as int?,
      spawning: spawning ?? this.spawning,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MergeState &&
      other.status == status &&
      identical(other.player, player) &&
      identical(other.catalog, catalog) &&
      other.localBoard == localBoard &&
      other.selectedIndex == selectedIndex &&
      other.feedback == feedback &&
      other.energyOverride == energyOverride &&
      other.spawning == spawning &&
      other.delivery == delivery &&
      listEquals(other.discoveryQueue, discoveryQueue);

  @override
  int get hashCode => Object.hash(
    status,
    player,
    catalog,
    localBoard,
    selectedIndex,
    feedback,
    energyOverride,
    spawning,
    delivery,
    Object.hashAll(discoveryQueue),
  );
}
