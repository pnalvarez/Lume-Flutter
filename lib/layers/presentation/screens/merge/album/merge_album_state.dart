import 'package:flutter/foundation.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_discovery_dialog.dart';

/// What the album draws for one item of a collection.
@immutable
class MergeAlbumSlotUi {
  const MergeAlbumSlotUi({
    required this.itemId,
    required this.chain,
    required this.level,
    required this.name,
    required this.isFound,
  });

  final String itemId;
  final String chain;
  final int level;

  /// Item name. Only drawn when [isFound]; a locked slot never shows it.
  final String name;

  /// Whether the player has discovered the item.
  final bool isFound;
}

/// What the album draws for one themed collection.
@immutable
class MergeAlbumCollectionUi {
  const MergeAlbumCollectionUi({
    required this.chain,
    required this.title,
    required this.slots,
  });

  final String chain;
  final String title;

  /// The collection's items, from the lowest level to the highest.
  final List<MergeAlbumSlotUi> slots;

  int get total => slots.length;
  int get foundCount => slots.where((slot) => slot.isFound).length;

  /// Share of the collection discovered, from 0 to 1.
  double get progress => total == 0 ? 0 : foundCount / total;

  bool get isComplete => total > 0 && foundCount == total;

  /// The progress as player-facing text, for example `3/8`.
  String get progressLabel => mergeAlbumProgress(foundCount, total);
}

@immutable
final class MergeAlbumState {
  const MergeAlbumState({
    this.status = MergeStatus.loading,
    this.player,
    this.catalog,
    this.openedItemId,
  });

  /// Collections the album shows, in order, with their titles. A chain the app
  /// does not know is left out.
  static const Map<String, String> collectionTitles = {
    'renaissance': mergeAlbumCollectionRenaissance,
    'impressionism': mergeAlbumCollectionImpressionism,
    'europe': mergeAlbumCollectionEurope,
    'americas': mergeAlbumCollectionAmericas,
  };

  final MergeStatus status;

  /// Server state of the player. Null until the first load succeeds.
  final MergePlayerState? player;

  /// Orders, items and museum stages. Null until the first load succeeds.
  final MergeCatalog? catalog;

  /// Catalog id of the item whose view is open, or null.
  final String? openedItemId;

  bool get isLoading => status == MergeStatus.loading;
  bool get isError => status == MergeStatus.error;
  bool get isOffline => status == MergeStatus.offline;

  /// Whether the album can be drawn.
  bool get isReady =>
      status == MergeStatus.ready && player != null && catalog != null;

  Set<String> get _foundIds => player?.discoveredItemIds ?? const {};

  /// The collections with the player's progress, in [collectionTitles] order.
  List<MergeAlbumCollectionUi> get collections {
    final items = catalog?.items ?? const <MergeCatalogItem>[];
    final found = _foundIds;
    final result = <MergeAlbumCollectionUi>[];
    for (final entry in collectionTitles.entries) {
      final ofChain = items.where((item) => item.chain == entry.key).toList()
        ..sort((a, b) => a.level.compareTo(b.level));
      if (ofChain.isEmpty) continue;
      result.add(
        MergeAlbumCollectionUi(
          chain: entry.key,
          title: entry.value,
          slots: [
            for (final item in ofChain)
              MergeAlbumSlotUi(
                itemId: item.id,
                chain: item.chain,
                level: item.level,
                name: item.name,
                isFound: found.contains(item.id),
              ),
          ],
        ),
      );
    }
    return result;
  }

  /// Items discovered across the shown collections.
  int get foundCount =>
      collections.fold(0, (sum, collection) => sum + collection.foundCount);

  /// Items across the shown collections.
  int get totalCount =>
      collections.fold(0, (sum, collection) => sum + collection.total);

  /// Share of every shown item discovered, from 0 to 1.
  double get progress => totalCount == 0 ? 0 : foundCount / totalCount;

  /// The total as player-facing text, for example `11/32`.
  String get progressLabel => mergeAlbumProgress(foundCount, totalCount);

  /// Whether the album is ready but has no collection to show.
  bool get isEmpty => isReady && collections.isEmpty;

  /// Whether the item [itemId] can be opened: it is in the catalog and the
  /// player has discovered it.
  bool canOpen(String itemId) =>
      isReady &&
      _foundIds.contains(itemId) &&
      catalog!.itemById(itemId) != null;

  /// What the item view shows, or null when none is open.
  MergeDiscoveryUi? get openedItem {
    final id = openedItemId;
    if (id == null || !canOpen(id)) return null;
    final item = catalog!.itemById(id)!;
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

  /// A copy with the given fields replaced. [clearOpenedItem] closes the item
  /// view.
  MergeAlbumState copyWith({
    MergeStatus? status,
    MergePlayerState? player,
    MergeCatalog? catalog,
    String? openedItemId,
    bool clearOpenedItem = false,
  }) {
    return MergeAlbumState(
      status: status ?? this.status,
      player: player ?? this.player,
      catalog: catalog ?? this.catalog,
      openedItemId: clearOpenedItem
          ? null
          : (openedItemId ?? this.openedItemId),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MergeAlbumState &&
      other.status == status &&
      identical(other.player, player) &&
      identical(other.catalog, catalog) &&
      other.openedItemId == openedItemId;

  @override
  int get hashCode => Object.hash(status, player, catalog, openedItemId);
}
