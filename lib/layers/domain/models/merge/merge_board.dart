import 'package:lume/layers/domain/models/merge/merge_item.dart';

/// Immutable 7×9 Merge board with at most one item per cell.
///
/// Cells are addressed by a row-major index from `0` to [cellCount] − 1.
class MergeBoard {
  MergeBoard._(List<MergeItem?> cells) : _cells = List.unmodifiable(cells);

  /// A board with no items.
  factory MergeBoard.empty() => MergeBoard._(List.filled(cellCount, null));

  /// A board from [cells], which must have exactly [cellCount] entries.
  factory MergeBoard.fromCells(List<MergeItem?> cells) {
    if (cells.length != cellCount) {
      throw ArgumentError.value(
        cells.length,
        'cells',
        'must have $cellCount entries',
      );
    }
    return MergeBoard._(cells);
  }

  /// The board a player saved, from its server snapshot
  /// (`{"version": 1, "cells": [null | {"chain": text, "level": 1..8}]}`).
  ///
  /// An empty or unreadable snapshot gives an empty board, and so does a cell
  /// that is not a valid item: a damaged save never stops the screen from
  /// opening.
  factory MergeBoard.fromSnapshot(Map<String, Object?> snapshot) {
    final cells = snapshot['cells'];
    if (cells is! List || cells.length != cellCount) return MergeBoard.empty();
    return MergeBoard._([for (final cell in cells) _itemFromCell(cell)]);
  }

  static MergeItem? _itemFromCell(Object? cell) {
    if (cell is! Map) return null;
    final chain = cell['chain'];
    final level = cell['level'];
    if (chain is! String || chain.isEmpty || level is! int) return null;
    if (level < MergeItem.minLevel || level > MergeItem.maxLevel) return null;
    return MergeItem(chainId: chain, level: level);
  }

  static const int columns = 7;
  static const int rows = 9;
  static const int cellCount = columns * rows;

  final List<MergeItem?> _cells;

  /// Cells in row-major order. Unmodifiable.
  List<MergeItem?> get cells => _cells;

  /// Row-major index for [row] and [column].
  static int indexOf({required int row, required int column}) {
    if (row < 0 || row >= rows || column < 0 || column >= columns) {
      throw RangeError('cell ($row, $column) is outside the board');
    }
    return row * columns + column;
  }

  /// Whether [index] is a valid cell.
  static bool isValidIndex(int index) => index >= 0 && index < cellCount;

  /// The item at [index], or null when the cell is free.
  MergeItem? itemAt(int index) {
    RangeError.checkValidIndex(index, _cells, 'index', cellCount);
    return _cells[index];
  }

  /// Indexes of free cells, in ascending order.
  List<int> get freeCells => [
    for (var i = 0; i < cellCount; i++)
      if (_cells[i] == null) i,
  ];

  /// Number of items on the board.
  int get itemCount => cellCount - freeCells.length;

  /// Whether no cell is free.
  bool get isFull => !_cells.contains(null);

  /// The snapshot the server stores for this board, the inverse of
  /// [MergeBoard.fromSnapshot].
  Map<String, Object?> toSnapshot() => {
    'version': 1,
    'cells': [
      for (final item in _cells)
        item == null ? null : {'chain': item.chainId, 'level': item.level},
    ],
  };

  /// A copy with [item] at [index].
  MergeBoard withItem(int index, MergeItem? item) {
    RangeError.checkValidIndex(index, _cells, 'index', cellCount);
    final next = List<MergeItem?>.of(_cells);
    next[index] = item;
    return MergeBoard._(next);
  }

  @override
  bool operator ==(Object other) {
    if (other is! MergeBoard) return false;
    for (var i = 0; i < cellCount; i++) {
      if (other._cells[i] != _cells[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_cells);
}
