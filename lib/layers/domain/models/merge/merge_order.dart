import 'package:lume/layers/domain/models/merge/merge_item.dart';

/// A character's request: deliver [requiredItems] for [coinReward] coins.
class MergeOrder {
  const MergeOrder({
    required this.id,
    required this.character,
    required this.text,
    required this.requiredItems,
    required this.coinReward,
    this.minMuseumStage = 1,
  });

  final String id;
  final String character;
  final String text;
  final List<MergeItem> requiredItems;
  final int coinReward;

  /// Museum stage the player must have reached for this order to appear.
  final int minMuseumStage;

  /// Whether [available] covers every required item, one item per slot.
  bool canBeFulfilledWith(Iterable<MergeItem> available) {
    final pool = List<MergeItem>.of(available);
    for (final required in requiredItems) {
      if (!pool.remove(required)) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is MergeOrder &&
      other.id == id &&
      other.character == character &&
      other.text == text &&
      other.coinReward == coinReward &&
      other.minMuseumStage == minMuseumStage &&
      _sameItems(other.requiredItems);

  bool _sameItems(List<MergeItem> other) {
    if (other.length != requiredItems.length) return false;
    for (var i = 0; i < requiredItems.length; i++) {
      if (other[i] != requiredItems[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    character,
    text,
    coinReward,
    minMuseumStage,
    Object.hashAll(requiredItems),
  );
}
