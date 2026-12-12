/// Server-side state of one Merge player.
///
/// Every field is server-authoritative; the client mirrors it. The board is
/// kept as the opaque snapshot the engine saved
/// (`{"version": 1, "cells": [...]}`), so this model does not depend on the
/// engine.
class MergePlayerState {
  const MergePlayerState({
    required this.boardSnapshot,
    required this.energy,
    required this.energyMax,
    required this.energyUpdatedAt,
    required this.energyRegenSeconds,
    required this.coins,
    required this.museumStage,
    required this.orders,
    required this.discoveries,
    required this.serverTime,
    this.unlocks = const [],
    this.energyGrantedToday = const [],
  });

  /// Last saved board; empty before the first `board_saved` event.
  final Map<String, Object?> boardSnapshot;

  /// Energy at [serverTime], already regenerated from the server clock.
  final int energy;
  final int energyMax;

  /// Start of the regeneration interval that [energy] belongs to.
  final DateTime energyUpdatedAt;

  /// Seconds needed to regenerate one point of energy.
  final int energyRegenSeconds;
  final int coins;
  final int museumStage;

  /// Keys unlocked by the museum stages reached so far, in stage order (for
  /// example `generator:globe`).
  final List<String> unlocks;

  /// Ledger reasons of the energy grants the server made today (the backend's
  /// day), for example `learning:card_read`. A reason shows once per grant, so
  /// a repeated reason may appear more than once.
  final List<String> energyGrantedToday;
  final List<MergePlayerOrder> orders;
  final List<MergeDiscovery> discoveries;

  /// Server clock when this state was read.
  final DateTime serverTime;

  /// Whether the player has saved a board before.
  bool get hasSavedBoard => boardSnapshot.isNotEmpty;

  /// Ids of the catalog items the player has discovered.
  Set<String> get discoveredItemIds => {
    for (final discovery in discoveries) discovery.itemId,
  };
}

enum MergeOrderStatus { active, delivered }

/// An order assigned to the player.
class MergePlayerOrder {
  const MergePlayerOrder({
    required this.orderId,
    required this.status,
    required this.assignedAt,
    this.deliveredAt,
  });

  /// Id of the catalog order.
  final String orderId;
  final MergeOrderStatus status;
  final DateTime assignedAt;
  final DateTime? deliveredAt;
}

/// A catalog item the player has discovered.
class MergeDiscovery {
  const MergeDiscovery({required this.itemId, required this.discoveredAt});

  /// Id of the catalog item.
  final String itemId;
  final DateTime discoveredAt;
}
