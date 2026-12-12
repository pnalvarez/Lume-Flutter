import 'package:flutter/material.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_tile.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';
import 'package:lume_design_system/atoms/motion/motion.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';

/// The 7×9 Merge board: one cell per [MergeBoard] index, each empty or holding
/// a [MergeItemTile].
///
/// Bloc-free: it draws [board] and reports taps and drags through callbacks.
/// Where an item may go, and what a drop does, is decided elsewhere.
///
/// Cells are addressed by the board's row-major index. The grid fills the
/// width it is given and keeps the board's proportions.
class MergeBoardGrid extends StatelessWidget {
  const MergeBoardGrid({
    super.key,
    required this.board,
    this.selectedIndex,
    this.dropTargetIndex,
    this.mergeReadyIndexes = const {},
    this.fullLabel,
    this.semanticLabelOf,
    this.onCellTap,
    this.onDragStart,
    this.onDragOver,
    this.onDrop,
  });

  final MergeBoard board;

  /// Cell the player picked, if any.
  final int? selectedIndex;

  /// Cell shown as a drop target regardless of a drag in progress. The grid
  /// also marks the cell under a dragged item by itself.
  final int? dropTargetIndex;

  /// Cells whose item can merge with a neighbor.
  final Set<int> mergeReadyIndexes;

  /// Shown under the grid while [board] is full. The caller owns the copy.
  final String? fullLabel;

  /// Spoken description of the item at a cell. The caller owns the copy.
  final String Function(int index, MergeItem item)? semanticLabelOf;

  /// A cell was tapped, empty or not.
  final ValueChanged<int>? onCellTap;

  /// The player started dragging the item at this cell.
  final ValueChanged<int>? onDragStart;

  /// A dragged item is over a cell: `(from, to)`.
  final void Function(int from, int to)? onDragOver;

  /// A dragged item was dropped on a cell: `(from, to)`.
  final void Function(int from, int to)? onDrop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final full = board.isFull;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacings.xs),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppMerge.cellRadius),
            border: Border.all(
              color: full ? scheme.tertiary : Colors.transparent,
              width: AppMerge.borderThick,
            ),
          ),
          child: AspectRatio(
            aspectRatio: MergeBoard.columns / MergeBoard.rows,
            child: LayoutBuilder(builder: _buildCells),
          ),
        ),
        if (full && fullLabel != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacings.xs),
            child: Text(
              fullLabel!,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.tertiary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCells(BuildContext context, BoxConstraints constraints) {
    const gap = AppMerge.cellGap;
    final cellSize = Size(
      (constraints.maxWidth - gap * (MergeBoard.columns - 1)) /
          MergeBoard.columns,
      (constraints.maxHeight - gap * (MergeBoard.rows - 1)) / MergeBoard.rows,
    );

    return Column(
      children: [
        for (var r = 0; r < MergeBoard.rows; r++) ...[
          if (r > 0) const SizedBox(height: gap),
          Expanded(
            child: Row(
              children: [
                for (var c = 0; c < MergeBoard.columns; c++) ...[
                  if (c > 0) const SizedBox(width: gap),
                  Expanded(
                    child: _cell(
                      MergeBoard.indexOf(row: r, column: c),
                      cellSize,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _cell(int index, Size cellSize) {
    final item = board.itemAt(index);

    return _BoardCell(
      index: index,
      item: item,
      cellSize: cellSize,
      selected: index == selectedIndex,
      mergeReady: mergeReadyIndexes.contains(index),
      forcedDropTarget: index == dropTargetIndex,
      semanticLabel: item == null ? null : semanticLabelOf?.call(index, item),
      onTap: onCellTap,
      onDragStart: onDragStart,
      onDragOver: onDragOver,
      onDrop: onDrop,
    );
  }
}

class _BoardCell extends StatelessWidget {
  const _BoardCell({
    required this.index,
    required this.item,
    required this.cellSize,
    required this.selected,
    required this.mergeReady,
    required this.forcedDropTarget,
    required this.semanticLabel,
    required this.onTap,
    required this.onDragStart,
    required this.onDragOver,
    required this.onDrop,
  });

  final int index;
  final MergeItem? item;
  final Size cellSize;
  final bool selected;
  final bool mergeReady;
  final bool forcedDropTarget;
  final String? semanticLabel;
  final ValueChanged<int>? onTap;
  final ValueChanged<int>? onDragStart;
  final void Function(int from, int to)? onDragOver;
  final void Function(int from, int to)? onDrop;

  @override
  Widget build(BuildContext context) {
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) {
        if (details.data == index) return false;
        onDragOver?.call(details.data, index);
        return true;
      },
      onAcceptWithDetails: (details) => onDrop?.call(details.data, index),
      builder: (context, candidates, rejected) {
        final over = forcedDropTarget || candidates.isNotEmpty;
        return _frame(context, over);
      },
    );
  }

  Widget _frame(BuildContext context, bool over) {
    final scheme = Theme.of(context).colorScheme;
    final style = AppMerge.cell(scheme, _cellState(over));
    final current = item;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: current == null ? () => onTap?.call(index) : null,
      child: Container(
        decoration: BoxDecoration(
          color: style.fill,
          borderRadius: BorderRadius.circular(AppMerge.cellRadius),
          border: Border.all(color: style.border, width: style.borderWidth),
        ),
        child: current == null ? null : _draggable(current),
      ),
    );
  }

  Widget _draggable(MergeItem current) {
    return Draggable<int>(
      data: index,
      onDragStarted: () => onDragStart?.call(index),
      feedback: SizedBox.fromSize(
        size: cellSize,
        child: Material(
          type: MaterialType.transparency,
          child: _tile(current, MergeItemTileState.dragging),
        ),
      ),
      childWhenDragging: const SizedBox.shrink(),
      child: _PopIn(
        key: ValueKey(current),
        child: _tile(current, _tileState()),
      ),
    );
  }

  MergeCellState _cellState(bool over) {
    if (over) return MergeCellState.dropTarget;
    if (item == null) return MergeCellState.empty;
    return MergeCellState.occupied;
  }

  MergeItemTileState _tileState() {
    if (selected) return MergeItemTileState.selected;
    if (mergeReady) return MergeItemTileState.mergeReady;
    return MergeItemTileState.idle;
  }

  Widget _tile(MergeItem current, MergeItemTileState state) {
    return MergeItemTile(
      chain: current.chainId,
      level: current.level,
      state: state,
      semanticLabel: semanticLabel,
      onTap: () => onTap?.call(index),
    );
  }
}

/// Grows its child from a smaller size when it first shows. A new key restarts
/// it, so an item that spawns or becomes the next level pops in.
class _PopIn extends StatelessWidget {
  const _PopIn({super.key, required this.child});

  final Widget child;

  static const double _startScale = 0.6;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: _startScale, end: 1),
      duration: AppMotion.slow,
      curve: AppMotion.decelerate,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: child,
    );
  }
}
