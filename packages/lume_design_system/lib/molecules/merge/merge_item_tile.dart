import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/colors/colors.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';
import 'package:lume_design_system/atoms/motion/motion.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/merge/merge_item_art.dart';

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
/// its chain.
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

  /// Size of the tile while it is dragged, relative to its resting size.
  static const double draggingScale = 1.08;

  /// Share of the tile that the art square fills.
  static const double _artShare = 0.8;

  static const double _draggingShadowAlpha = 0.25;
  static const double _glowAlpha = 0.6;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final look = _look(scheme, AppMerge.accentForChain(chain));
    final marker = AppMerge.level(level);

    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      selected: state == MergeItemTileState.selected,
      child: AnimatedScale(
        scale: state == MergeItemTileState.dragging ? draggingScale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          decoration: BoxDecoration(
            color: look.fill,
            borderRadius: BorderRadius.circular(AppMerge.cellRadius),
            border: Border.all(color: look.border, width: look.borderWidth),
            boxShadow: look.shadows,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: BorderRadius.circular(AppMerge.cellRadius),
              child: Stack(
                children: [
                  Center(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final side = constraints.biggest.shortestSide;
                        return artSource.build(
                          context,
                          chain: chain,
                          level: level,
                          size: side * _artShare,
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: AppMerge.levelMarkerInset,
                    right: AppMerge.levelMarkerInset,
                    child: _LevelMarker(level: level, marker: marker),
                  ),
                  if (state == MergeItemTileState.mergeReady)
                    Positioned(
                      bottom: AppMerge.levelMarkerInset,
                      right: AppMerge.levelMarkerInset,
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: AppSizes.iconXs,
                        color: look.border,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  _TileLook _look(ColorScheme scheme, MergeChainAccent? accent) {
    final fill = accent?.container ?? scheme.surfaceContainerLowest;
    final resting = accent?.accent ?? scheme.outline;
    return switch (state) {
      MergeItemTileState.idle => _TileLook(
        fill: fill,
        border: resting,
        borderWidth: AppMerge.borderThin,
      ),
      MergeItemTileState.selected => _TileLook(
        fill: fill,
        border: scheme.primary,
        borderWidth: AppMerge.borderThick,
      ),
      MergeItemTileState.mergeReady => _TileLook(
        fill: fill,
        border: resting,
        borderWidth: AppMerge.borderThick,
        shadows: [
          BoxShadow(
            color: resting.withValues(alpha: _glowAlpha),
            blurRadius: AppMerge.cellRadius,
            spreadRadius: AppMerge.borderThin,
          ),
        ],
      ),
      MergeItemTileState.dragging => _TileLook(
        fill: fill,
        border: resting,
        borderWidth: AppMerge.borderThin,
        shadows: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: _draggingShadowAlpha),
            blurRadius: AppMerge.cellRadius,
            offset: const Offset(0, AppMerge.cellRadius / 2),
          ),
        ],
      ),
    };
  }
}

class _TileLook {
  const _TileLook({
    required this.fill,
    required this.border,
    required this.borderWidth,
    this.shadows = const [],
  });

  final Color fill;
  final Color border;
  final double borderWidth;
  final List<BoxShadow> shadows;
}

class _LevelMarker extends StatelessWidget {
  const _LevelMarker({required this.level, required this.marker});

  final int level;
  final MergeLevelMarker marker;

  @override
  Widget build(BuildContext context) {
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
