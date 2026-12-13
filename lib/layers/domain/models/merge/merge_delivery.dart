import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';

/// Pure rules for handing an order's items over from the board.
abstract final class MergeDelivery {
  /// The board without one item for each entry of [required], taking the
  /// first matching cell each time. Returns null when the board does not hold
  /// every required item. [board] is not changed.
  static MergeBoard? takeItems(
    MergeBoard board,
    Iterable<MergeItemRef> required,
  ) {
    var next = board;
    for (final ref in required) {
      final index = next.cells.indexWhere(
        (item) =>
            item != null &&
            item.chainId == ref.chain &&
            item.level == ref.level,
      );
      if (index < 0) return null;
      next = next.withItem(index, null);
    }
    return next;
  }

  /// The server snapshot of [board]
  /// (`{"version": 1, "cells": [null | {"chain", "level"}]}`).
  static Map<String, Object?> snapshotOf(MergeBoard board) => {
    'version': 1,
    'cells': [
      for (final item in board.cells)
        item == null ? null : {'chain': item.chainId, 'level': item.level},
    ],
  };
}
