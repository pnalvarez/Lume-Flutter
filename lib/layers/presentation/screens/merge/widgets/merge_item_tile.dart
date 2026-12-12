import 'package:flutter/material.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_art.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/tiles/board_tile.dart';

/// How a [MergeItemTile] is shown on the board.
enum MergeItemTileState {
  /// Resting on the board.
  idle,

  /// The player picked this item.
  selected,

  /// Another item of the same chain and level is next to it, so they merge.
  mergeReady,

  /// Being dragged by the player.
  dragging,
}

/// One item on the Merge board: its art, the level marker and the accent of
/// its chain, drawn with the design system [BoardTile].
///
/// Bloc-free: it takes the item data, a [state] and callbacks only. Dragging,
/// selecting and merging are decided elsewhere. The tile fills the space its
/// parent gives it, so a board cell sets the size.
class MergeItemTile extends StatelessWidget {
  const MergeItemTile({
    super.key,
    required this.chain,
    required this.level,
    this.state = MergeItemTileState.idle,
    this.onTap,
    this.onLongPress,
    this.artSource = const MergeEmojiArtSource(),
    this.semanticLabel,
  });

  /// Catalog chain of the item, for example `renaissance`.
  final String chain;

  /// Item level, from [AppMerge.minLevel] to [AppMerge.maxLevel].
  final int level;

  final MergeItemTileState state;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Where the art comes from. Replace it to swap the placeholder art.
  final MergeItemArtSource artSource;

  /// Spoken description of the item. The caller owns the copy.
  final String? semanticLabel;

  /// Share of the tile that the art square fills.
  static const double _artShare = 0.8;

  /// Accent of the chain a catalog item belongs to: Art for `renaissance` and
  /// `impressionism`, Geography for `europe` and `americas`. Null for a chain
  /// the catalog does not define yet.
  static MergeChainAccent? accentForChain(String chain) {
    return switch (chain) {
      'renaissance' || 'impressionism' => AppMerge.Chain.art,
      'europe' || 'americas' => AppMerge.Chain.geography,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final accent = accentForChain(chain);

    return BoardTile(
      accent: accent?.accent,
      tint: accent?.container,
      state: switch (state) {
        MergeItemTileState.idle => BoardTileState.idle,
        MergeItemTileState.selected => BoardTileState.selected,
        MergeItemTileState.mergeReady => BoardTileState.highlighted,
        MergeItemTileState.dragging => BoardTileState.dragging,
      },
      onTap: onTap,
      onLongPress: onLongPress,
      semanticLabel: semanticLabel,
      badge: _LevelMarker(level: level),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return artSource.build(
            context,
            chain: chain,
            level: level,
            size: constraints.biggest.shortestSide * _artShare,
          );
        },
      ),
    );
  }
}

class _LevelMarker extends StatelessWidget {
  const _LevelMarker({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final marker = AppMerge.level(level);

    return Container(
      width: AppMerge.levelMarkerSize,
      height: AppMerge.levelMarkerSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: marker.background,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$level',
        textScaler: TextScaler.noScaling,
        style: typ.labelS.copyWith(color: marker.foreground, height: 1),
      ),
    );
  }
}
