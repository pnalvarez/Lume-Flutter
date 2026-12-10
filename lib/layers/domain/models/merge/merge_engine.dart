import 'dart:math';

import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';

/// Result of a successful merge.
class MergeResult {
  const MergeResult({
    required this.board,
    required this.created,
    required this.cell,
  });

  /// Board after the merge. The source cell is free.
  final MergeBoard board;

  /// The next-level item that now sits at [cell].
  final MergeItem created;

  /// Cell that holds [created] (the cell the item was dropped on).
  final int cell;
}

/// Pure rules of the classic Merge board. No Flutter, no persistence, no
/// energy or orders (those are server-side).
abstract final class MergeEngine {
  /// Spawns a level-1 item of [chainId] into a free cell.
  ///
  /// Picks the first free cell, or a random one when [random] is given.
  /// Returns null when the board is full.
  static MergeBoard? spawn(
    MergeBoard board, {
    required String chainId,
    Random? random,
  }) {
    final free = board.freeCells;
    if (free.isEmpty) return null;
    final cell = random == null
        ? free.first
        : free[random.nextInt(free.length)];
    return board.withItem(
      cell,
      MergeItem(chainId: chainId, level: MergeItem.minLevel),
    );
  }

  /// Whether the item at [from] can be dropped on the item at [to].
  static bool canMerge(MergeBoard board, {required int from, required int to}) {
    if (from == to) return false;
    if (!MergeBoard.isValidIndex(from) || !MergeBoard.isValidIndex(to)) {
      return false;
    }
    final source = board.itemAt(from);
    final target = board.itemAt(to);
    if (source == null || target == null) return false;
    return source.canMergeWith(target);
  }

  /// Merges the item at [from] into the item at [to].
  ///
  /// The result is one next-level item at [to]; [from] becomes free. Returns
  /// null when [canMerge] is false.
  static MergeResult? merge(
    MergeBoard board, {
    required int from,
    required int to,
  }) {
    if (!canMerge(board, from: from, to: to)) return null;
    final created = board.itemAt(to)!.next!;
    final next = board.withItem(from, null).withItem(to, created);
    return MergeResult(board: next, created: created, cell: to);
  }
}
