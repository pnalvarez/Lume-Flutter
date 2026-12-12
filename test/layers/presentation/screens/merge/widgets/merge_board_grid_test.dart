import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_board_grid.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_tile.dart';

const _item = MergeItem(chainId: 'europe', level: 2);

Widget _host(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Center(child: SizedBox(width: 350, child: child)),
    ),
  );
}

MergeBoard _full() {
  return MergeBoard.fromCells(List.filled(MergeBoard.cellCount, _item));
}

void main() {
  group('MergeBoardGrid', () {
    testWidgets('an empty board has no item tiles', (tester) async {
      await tester.pumpWidget(_host(MergeBoardGrid(board: MergeBoard.empty())));
      expect(find.byType(MergeItemTile), findsNothing);
      expect(find.byType(DragTarget<int>), findsNWidgets(63));
    });

    testWidgets('draws one tile per item', (tester) async {
      final board = MergeBoard.empty().withItem(0, _item).withItem(62, _item);
      await tester.pumpWidget(_host(MergeBoardGrid(board: board)));
      expect(find.byType(MergeItemTile), findsNWidgets(2));
    });

    testWidgets('a full board shows the full label', (tester) async {
      await tester.pumpWidget(
        _host(MergeBoardGrid(board: _full(), fullLabel: 'Full')),
      );
      expect(find.text('Full'), findsOneWidget);
      expect(find.byType(MergeItemTile), findsNWidgets(63));
    });

    testWidgets('a board with a free cell has no full label', (tester) async {
      final board = _full().withItem(10, null);
      await tester.pumpWidget(
        _host(MergeBoardGrid(board: board, fullLabel: 'Full')),
      );
      expect(find.text('Full'), findsNothing);
    });

    testWidgets('reports the index of a tapped item', (tester) async {
      final taps = <int>[];
      final board = MergeBoard.empty().withItem(0, _item);
      await tester.pumpWidget(
        _host(MergeBoardGrid(board: board, onCellTap: taps.add)),
      );
      await tester.tap(find.byType(MergeItemTile));
      expect(taps, [0]);
    });

    testWidgets('reports the index of a tapped empty cell', (tester) async {
      final taps = <int>[];
      await tester.pumpWidget(
        _host(MergeBoardGrid(board: MergeBoard.empty(), onCellTap: taps.add)),
      );
      await tester.tap(find.byType(DragTarget<int>).at(5));
      expect(taps, [5]);
    });

    testWidgets('dragging an item reports from and to', (tester) async {
      final started = <int>[];
      final drops = <(int, int)>[];
      final board = MergeBoard.empty().withItem(0, _item);
      await tester.pumpWidget(
        _host(
          MergeBoardGrid(
            board: board,
            onDragStart: started.add,
            onDrop: (from, to) => drops.add((from, to)),
          ),
        ),
      );
      final target = tester.getCenter(find.byType(DragTarget<int>).at(1));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(MergeItemTile)),
      );
      await gesture.moveTo(target);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(started, [0]);
      expect(drops, [(0, 1)]);
    });

    testWidgets('marks selected and merge-ready tiles', (tester) async {
      final board = MergeBoard.empty().withItem(0, _item).withItem(1, _item);
      await tester.pumpWidget(
        _host(
          MergeBoardGrid(
            board: board,
            selectedIndex: 0,
            mergeReadyIndexes: const {1},
          ),
        ),
      );
      final tiles = tester.widgetList<MergeItemTile>(
        find.byType(MergeItemTile),
      );
      expect(tiles.map((t) => t.state), [
        MergeItemTileState.selected,
        MergeItemTileState.mergeReady,
      ]);
    });
  });
}
