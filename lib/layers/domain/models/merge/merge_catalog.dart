/// Read-only Merge content: items, orders and museum stages.
class MergeCatalog {
  const MergeCatalog({
    required this.items,
    required this.orders,
    required this.museumStages,
  });

  final List<MergeCatalogItem> items;
  final List<MergeCatalogOrder> orders;
  final List<MergeCatalogMuseumStage> museumStages;

  /// The catalog item with [id], or null when it is unknown.
  MergeCatalogItem? itemById(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// The catalog item for [chain] at [level], or null when it is unknown.
  MergeCatalogItem? itemAt({required String chain, required int level}) {
    for (final item in items) {
      if (item.chain == chain && item.level == level) return item;
    }
    return null;
  }
}

/// One of the 32 board items, with the fact shown when it is discovered.
class MergeCatalogItem {
  const MergeCatalogItem({
    required this.id,
    required this.generator,
    required this.chain,
    required this.level,
    required this.name,
    required this.creatorOrPeriod,
    required this.curiosity,
    this.detailImageRef,
    this.trailId,
    this.submoduleId,
  });

  final String id;

  /// Generator that spawns this chain (`easel` or `globe`).
  final String generator;

  /// Chain identifier (for example `renaissance`).
  final String chain;

  /// Level inside the chain, from 1 to 8.
  final int level;
  final String name;
  final String creatorOrPeriod;
  final String curiosity;

  /// Reference to the detail image; null until hosting is settled.
  final String? detailImageRef;

  /// Trail this item links back to, when set.
  final int? trailId;

  /// Submodule this item links back to, when set.
  final int? submoduleId;
}

/// An item a catalog order asks for.
class MergeItemRef {
  const MergeItemRef({required this.chain, required this.level});

  final String chain;
  final int level;

  @override
  bool operator ==(Object other) =>
      other is MergeItemRef && other.chain == chain && other.level == level;

  @override
  int get hashCode => Object.hash(chain, level);
}

/// A character's request from the catalog.
class MergeCatalogOrder {
  const MergeCatalogOrder({
    required this.id,
    required this.slug,
    required this.character,
    required this.text,
    required this.requiredItems,
    required this.coinReward,
    required this.minMuseumStage,
  });

  final String id;
  final String slug;
  final String character;
  final String text;
  final List<MergeItemRef> requiredItems;
  final int coinReward;

  /// Museum stage the player must have reached for the order to appear.
  final int minMuseumStage;
}

/// One museum stage from the catalog.
class MergeCatalogMuseumStage {
  const MergeCatalogMuseumStage({
    required this.stage,
    required this.name,
    required this.coinCost,
    required this.unlocks,
  });

  final int stage;
  final String name;
  final int coinCost;

  /// Plain keys of what the stage unlocks (for example `generator:globe`).
  final List<String> unlocks;
}
