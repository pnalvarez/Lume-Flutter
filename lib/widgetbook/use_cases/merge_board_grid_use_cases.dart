import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_board_grid.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _chains = ['renaissance', 'impressionism', 'europe', 'americas'];

MergeBoard _partlyFilled() {
  var board = MergeBoard.empty();
  for (var i = 0; i < MergeBoard.cellCount; i += 3) {
    board = board.withItem(
      i,
      MergeItem(
        chainId: _chains[(i ~/ 3) % _chains.length],
        level: 1 + (i ~/ 3) % 4,
      ),
    );
  }
  return board;
}

MergeBoard _full() {
  var board = MergeBoard.empty();
  for (var i = 0; i < MergeBoard.cellCount; i++) {
    board = board.withItem(
      i,
      MergeItem(
        chainId: _chains[i % _chains.length],
        level: 1 + i % MergeItem.maxLevel,
      ),
    );
  }
  return board;
}

Widget _frame(Widget grid) {
  return SingleChildScrollView(
    padding: const EdgeInsets.all(AppSpacings.m),
    child: grid,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Board',
  name: 'Empty',
  type: MergeBoardGrid,
)
Widget mergeBoardEmpty(BuildContext context) {
  return _frame(MergeBoardGrid(board: MergeBoard.empty()));
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Board',
  name: 'Partly filled',
  type: MergeBoardGrid,
)
Widget mergeBoardPartlyFilled(BuildContext context) {
  return _frame(
    MergeBoardGrid(
      board: _partlyFilled(),
      selectedIndex: 3,
      mergeReadyIndexes: const {6, 9},
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Board',
  name: 'Full',
  type: MergeBoardGrid,
)
Widget mergeBoardFullState(BuildContext context) {
  return _frame(MergeBoardGrid(board: _full(), fullLabel: mergeBoardFull));
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Board',
  name: 'Drag over',
  type: MergeBoardGrid,
)
Widget mergeBoardDragOver(BuildContext context) {
  return _frame(MergeBoardGrid(board: _partlyFilled(), dropTargetIndex: 4));
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Board',
  name: 'Interactive',
  type: MergeBoardGrid,
)
Widget mergeBoardInteractive(BuildContext context) {
  return _frame(const _InteractiveBoard());
}

/// Demo only: moves an item to a free cell and swaps with an occupied one.
/// The real rules live in the engine, not in the grid.
class _InteractiveBoard extends StatefulWidget {
  const _InteractiveBoard();

  @override
  State<_InteractiveBoard> createState() => _InteractiveBoardState();
}

class _InteractiveBoardState extends State<_InteractiveBoard> {
  MergeBoard _board = _partlyFilled();
  int? _selected;

  void _move(int from, int to) {
    final moved = _board.itemAt(from);
    final other = _board.itemAt(to);
    setState(() {
      _board = _board.withItem(to, moved).withItem(from, other);
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MergeBoardGrid(
      board: _board,
      selectedIndex: _selected,
      onCellTap: (index) => setState(() => _selected = index),
      onDrop: _move,
    );
  }
}
