import 'package:flutter/foundation.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';

/// Where an order delivery is.
enum MergeDeliveryStatus {
  /// No delivery under way and nothing to tell the player.
  idle,

  /// The server is checking the delivery.
  delivering,

  /// The server accepted it; the reaction is shown.
  delivered,

  /// The board does not hold every item of the order.
  missingItems,

  /// The server refused it, for example because the order is no longer open.
  rejected,

  /// The delivery could not reach the server.
  failed,
}

/// What the character says and what the player learns after a delivery.
@immutable
class MergeDeliveryReaction {
  const MergeDeliveryReaction({
    required this.character,
    required this.line,
    required this.coinsAwarded,
    this.itemName,
    this.curiosity,
  });

  /// Builds the reaction to [order]: a short line from its character and the
  /// curiosity of the highest-level item it asked for. The curiosity is null
  /// when the catalog has none.
  factory MergeDeliveryReaction.from({
    required MergeCatalogOrder order,
    required MergeCatalog catalog,
    required int coinsAwarded,
  }) {
    MergeCatalogItem? best;
    for (final ref in order.requiredItems) {
      final item = catalog.itemAt(chain: ref.chain, level: ref.level);
      if (item == null || item.curiosity.trim().isEmpty) continue;
      if (best == null || item.level > best.level) best = item;
    }
    return MergeDeliveryReaction(
      character: order.character,
      line: mergeDeliveryReactionLine,
      coinsAwarded: coinsAwarded,
      itemName: best?.name,
      curiosity: best?.curiosity,
    );
  }

  final String character;

  /// Short line the character says.
  final String line;

  /// Coins the delivery paid.
  final int coinsAwarded;

  /// Name of the item the curiosity is about.
  final String? itemName;

  /// Fact shown with the reaction.
  final String? curiosity;

  @override
  bool operator ==(Object other) =>
      other is MergeDeliveryReaction &&
      other.character == character &&
      other.line == line &&
      other.coinsAwarded == coinsAwarded &&
      other.itemName == itemName &&
      other.curiosity == curiosity;

  @override
  int get hashCode =>
      Object.hash(character, line, coinsAwarded, itemName, curiosity);
}

/// The order delivery of the Merge screen.
@immutable
class MergeDeliveryState {
  const MergeDeliveryState({
    this.status = MergeDeliveryStatus.idle,
    this.orderId,
    this.reaction,
  });

  final MergeDeliveryStatus status;

  /// Id of the order the delivery is about.
  final String? orderId;

  /// Set when [status] is [MergeDeliveryStatus.delivered].
  final MergeDeliveryReaction? reaction;

  bool get isBusy => status == MergeDeliveryStatus.delivering;

  bool get isDelivered =>
      status == MergeDeliveryStatus.delivered && reaction != null;

  /// What to tell the player, or null when there is nothing to tell.
  String? get notice => switch (status) {
    MergeDeliveryStatus.delivering => mergeDeliveryDelivering,
    MergeDeliveryStatus.missingItems => mergeDeliveryMissingItems,
    MergeDeliveryStatus.rejected => mergeDeliveryRejected,
    MergeDeliveryStatus.failed => mergeDeliveryFailed,
    _ => null,
  };

  /// Whether [notice] is a problem and not progress.
  bool get isProblem =>
      status == MergeDeliveryStatus.missingItems ||
      status == MergeDeliveryStatus.rejected ||
      status == MergeDeliveryStatus.failed;

  @override
  bool operator ==(Object other) =>
      other is MergeDeliveryState &&
      other.status == status &&
      other.orderId == orderId &&
      other.reaction == reaction;

  @override
  int get hashCode => Object.hash(status, orderId, reaction);
}

/// What a delivery takes from the board.
@immutable
class MergeDeliveryPlan {
  const MergeDeliveryPlan({required this.order, required this.boardAfter});

  final MergeCatalogOrder order;

  /// The board once the order's items are gone.
  final MergeBoard boardAfter;
}
