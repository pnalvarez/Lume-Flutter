import 'package:flutter/foundation.dart';

@immutable
sealed class MergeAlbumEvent {
  const MergeAlbumEvent();
}

/// Opens the screen: loads the state and the catalog, then keeps watching
/// the player's state.
final class MergeAlbumStarted extends MergeAlbumEvent {
  const MergeAlbumStarted();
}

/// Tries the first load again after an error or while offline.
final class MergeAlbumRetried extends MergeAlbumEvent {
  const MergeAlbumRetried();
}

/// The player tapped the item [itemId] in the album.
final class MergeAlbumItemOpened extends MergeAlbumEvent {
  const MergeAlbumItemOpened(this.itemId);

  /// Catalog item id.
  final String itemId;
}

/// The item view was closed.
final class MergeAlbumItemClosed extends MergeAlbumEvent {
  const MergeAlbumItemClosed();
}
