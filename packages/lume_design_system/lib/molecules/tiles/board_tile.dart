import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/motion/motion.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';

/// How a [BoardTile] is shown.
enum BoardTileState {
  /// Resting.
  idle,

  /// Picked by the player.
  selected,

  /// Called out, for example when it can combine with a neighbor.
  highlighted,

  /// Being dragged.
  dragging,
}

/// Square tile for a board: centered [child], an optional [badge] in the top
/// right corner and an optional [accent] and [tint] for border and fill.
///
/// Bloc-free and content-agnostic: the caller supplies the art, the badge and
/// the colors, and decides what each [BoardTileState] means. The tile fills the
/// space its parent gives it, so a board cell sets the size.
///
/// ```dart
/// BoardTile(
///   accent: Colors.teal,
///   tint: Colors.teal.shade50,
///   badge: Text('3'),
///   state: BoardTileState.selected,
///   onTap: select,
///   child: Icon(Icons.star),
/// )
/// ```
class BoardTile extends StatelessWidget {
  const BoardTile({
    super.key,
    required this.child,
    this.badge,
    this.accent,
    this.tint,
    this.state = BoardTileState.idle,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
  });

  /// Content in the middle of the tile.
  final Widget child;

  /// Shown in the top right corner.
  final Widget? badge;

  /// Border color at rest and when highlighted or dragged. Defaults to the
  /// theme outline.
  final Color? accent;

  /// Fill color. Defaults to the theme surface.
  final Color? tint;

  final BoardTileState state;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Spoken description of the tile. The caller owns the copy.
  final String? semanticLabel;

  /// Size of the tile while it is dragged, relative to its resting size.
  static const double draggingScale = 1.08;

  static const double borderThin = 1;
  static const double borderThick = 2;

  static const double _radius = AppRadius.s;
  static const double _inset = AppSpacings.xs;
  static const double _draggingShadowAlpha = 0.25;
  static const double _glowAlpha = 0.6;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final look = _look(scheme);

    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      selected: state == BoardTileState.selected,
      child: AnimatedScale(
        scale: state == BoardTileState.dragging ? draggingScale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          decoration: BoxDecoration(
            color: tint ?? scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(color: look.border, width: look.borderWidth),
            boxShadow: look.shadows,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: BorderRadius.circular(_radius),
              child: Stack(
                children: [
                  Center(child: child),
                  if (badge != null)
                    Positioned(top: _inset, right: _inset, child: badge!),
                  if (state == BoardTileState.highlighted)
                    Positioned(
                      bottom: _inset,
                      right: _inset,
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

  _TileLook _look(ColorScheme scheme) {
    final resting = accent ?? scheme.outline;
    return switch (state) {
      BoardTileState.idle => _TileLook(
        border: resting,
        borderWidth: borderThin,
      ),
      BoardTileState.selected => _TileLook(
        border: scheme.primary,
        borderWidth: borderThick,
      ),
      BoardTileState.highlighted => _TileLook(
        border: resting,
        borderWidth: borderThick,
        shadows: [
          BoxShadow(
            color: resting.withValues(alpha: _glowAlpha),
            blurRadius: _radius,
            spreadRadius: borderThin,
          ),
        ],
      ),
      BoardTileState.dragging => _TileLook(
        border: resting,
        borderWidth: borderThin,
        shadows: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: _draggingShadowAlpha),
            blurRadius: _radius,
            offset: const Offset(0, _radius / 2),
          ),
        ],
      ),
    };
  }
}

class _TileLook {
  const _TileLook({
    required this.border,
    required this.borderWidth,
    this.shadows = const [],
  });

  final Color border;
  final double borderWidth;
  final List<BoxShadow> shadows;
}
