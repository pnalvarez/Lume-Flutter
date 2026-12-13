import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_board_grid.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_generator_dock.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_hud.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_order_card.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

const _catalog = MergeCatalog(
  items: [],
  orders: [
    MergeCatalogOrder(
      id: 'o1',
      slug: 'o1',
      character: 'Marina',
      text: 'Preciso de uma peça.',
      requiredItems: [MergeItemRef(chain: 'europe', level: 1)],
      coinReward: 40,
      minMuseumStage: 1,
    ),
  ],
  museumStages: [],
);

MergeState _ready({int energy = 62, bool withOrder = true}) {
  final now = DateTime.utc(2026, 12, 12);
  return MergeState(
    status: MergeStatus.ready,
    catalog: _catalog,
    player: MergePlayerState(
      boardSnapshot: {
        'version': 1,
        'cells': [
          for (var i = 0; i < MergeBoard.cellCount; i++)
            i == 4 ? {'chain': 'europe', 'level': 1} : null,
        ],
      },
      energy: energy,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: 1200,
      museumStage: 1,
      unlocks: const ['generator:easel'],
      orders: withOrder
          ? [
              MergePlayerOrder(
                orderId: 'o1',
                status: MergeOrderStatus.active,
                assignedAt: now,
              ),
            ]
          : const [],
      discoveries: const [],
      serverTime: now,
    ),
  );
}

Widget _host(MergeBody body) =>
    MaterialApp(theme: lumeLightTheme(), home: body);

void main() {
  testWidgets('ready state shows the HUD, orders, board and dock', (
    tester,
  ) async {
    await tester.pumpWidget(_host(MergeBody(state: _ready(), onBack: () {})));

    expect(find.text(mergeTitle), findsOneWidget);
    expect(find.byType(MergeHud), findsOneWidget);
    expect(find.text('1.200'), findsOneWidget);
    expect(find.text('Marina'), findsOneWidget);
    expect(find.byType(MergeBoardGrid), findsOneWidget);
    expect(find.byType(MergeGeneratorDock), findsOneWidget);
    expect(find.text(mergeGeneratorEasel), findsOneWidget);
  });

  testWidgets('the order strip is hidden when there are no open orders', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(MergeBody(state: _ready(withOrder: false), onBack: () {})),
    );

    expect(find.byType(MergeOrderCard), findsNothing);
  });

  testWidgets('without energy the dock says why and does not spawn', (
    tester,
  ) async {
    final spawned = <MergeGeneratorKind>[];
    await tester.pumpWidget(
      _host(
        MergeBody(
          state: _ready(energy: 0),
          onBack: () {},
          onSpawn: spawned.add,
        ),
      ),
    );

    expect(find.text(mergeGeneratorNoEnergy), findsOneWidget);
    await tester.tap(find.text(mergeGeneratorEasel));
    expect(spawned, isEmpty);
  });

  testWidgets('with energy a generator tap reports the generator', (
    tester,
  ) async {
    final spawned = <MergeGeneratorKind>[];
    await tester.pumpWidget(
      _host(MergeBody(state: _ready(), onBack: () {}, onSpawn: spawned.add)),
    );

    await tester.tap(find.text(mergeGeneratorEasel));

    expect(spawned, [MergeGeneratorKind.easel]);
  });

  testWidgets('loading shows no board', (tester) async {
    await tester.pumpWidget(
      _host(MergeBody(state: const MergeState(), onBack: () {})),
    );

    expect(find.byType(MergeBoardGrid), findsNothing);
    expect(find.byType(MergeHud), findsNothing);
  });

  testWidgets('error shows the message and retries', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      _host(
        MergeBody(
          state: const MergeState(status: MergeStatus.error),
          onBack: () {},
          onRetry: () => retried++,
        ),
      ),
    );

    expect(find.text(mergeLoadError), findsOneWidget);
    await tester.tap(find.text(mergeRetry));
    expect(retried, 1);
  });

  testWidgets('offline says Merge needs a connection and retries', (
    tester,
  ) async {
    var retried = 0;
    await tester.pumpWidget(
      _host(
        MergeBody(
          state: const MergeState(status: MergeStatus.offline),
          onBack: () {},
          onRetry: () => retried++,
        ),
      ),
    );

    expect(find.text(mergeOfflineTitle), findsOneWidget);
    expect(find.text(mergeOfflineMessage), findsOneWidget);
    await tester.tap(find.text(mergeRetry));
    expect(retried, 1);
  });

  testWidgets('the album entry shows in the header and reports the tap', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      _host(
        MergeBody(
          state: _ready(),
          onBack: () {},
          onAlbumPressed: () => opened++,
        ),
      ),
    );

    await tester.tap(find.byTooltip(mergeAlbumEntry));

    expect(opened, 1);
  });

  testWidgets('without an album callback the entry is hidden', (tester) async {
    await tester.pumpWidget(
      _host(MergeBody(state: _ready(), onBack: () {})),
    );

    expect(find.byTooltip(mergeAlbumEntry), findsNothing);
  });
}
