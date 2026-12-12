import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_board_grid.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_tile.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

const _europe1 = MergeItem(chainId: 'europe', level: 1);

MergeState _ready({
  MergeFeedback? feedback,
  int? selectedIndex,
  MergeBoard? localBoard,
}) {
  final now = DateTime.utc(2026, 12, 12);
  return MergeState(
    status: MergeStatus.ready,
    catalog: const MergeCatalog(items: [], orders: [], museumStages: []),
    player: MergePlayerState(
      boardSnapshot: const {},
      energy: 10,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: 0,
      museumStage: 1,
      unlocks: const ['generator:easel'],
      orders: const [],
      discoveries: const [],
      serverTime: now,
    ),
    localBoard:
        localBoard ??
        MergeBoard.empty().withItem(0, _europe1).withItem(1, _europe1),
    selectedIndex: selectedIndex,
    feedback: feedback,
  );
}

Widget _host(Widget body) => MaterialApp(theme: lumeLightTheme(), home: body);

void main() {
  testWidgets('tapping an item reports its cell', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(
      _host(MergeBody(state: _ready(), onBack: () {}, onCellTap: taps.add)),
    );

    await tester.tap(find.byType(MergeItemTile).first);

    expect(taps, [0]);
  });

  testWidgets('the picked item is drawn as selected', (tester) async {
    await tester.pumpWidget(
      _host(MergeBody(state: _ready(selectedIndex: 0), onBack: () {})),
    );

    final grid = tester.widget<MergeBoardGrid>(find.byType(MergeBoardGrid));

    expect(grid.selectedIndex, 0);
    expect(grid.mergeReadyIndexes, {1});
  });

  testWidgets('a board message shows and goes away', (tester) async {
    await tester.pumpWidget(
      _host(
        MergeBody(
          state: _ready(feedback: MergeFeedback.noEnergy),
          onBack: () {},
        ),
      ),
    );
    expect(find.text(mergeFeedbackNoEnergy), findsOneWidget);

    await tester.pumpWidget(
      _host(MergeBody(state: _ready(), onBack: () {})),
    );
    await tester.pumpAndSettle();

    expect(find.text(mergeFeedbackNoEnergy), findsNothing);
  });

  testWidgets('a merged item pops in without errors', (tester) async {
    await tester.pumpWidget(
      _host(MergeBody(state: _ready(), onBack: () {})),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _host(
        MergeBody(
          state: _ready(
            localBoard: MergeBoard.empty().withItem(
              1,
              const MergeItem(chainId: 'europe', level: 2),
            ),
          ),
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MergeItemTile), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
