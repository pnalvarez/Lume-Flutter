import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_delivery_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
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

MergeState _ready({MergeDeliveryState delivery = const MergeDeliveryState()}) {
  final now = DateTime.utc(2026, 12, 12);
  return MergeState(
    status: MergeStatus.ready,
    catalog: _catalog,
    delivery: delivery,
    player: MergePlayerState(
      boardSnapshot: {
        'version': 1,
        'cells': [
          for (var i = 0; i < MergeBoard.cellCount; i++)
            i == 4 ? {'chain': 'europe', 'level': 1} : null,
        ],
      },
      energy: 50,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: 10,
      museumStage: 1,
      unlocks: const ['generator:easel'],
      orders: [
        MergePlayerOrder(
          orderId: 'o1',
          status: MergeOrderStatus.active,
          assignedAt: now,
        ),
      ],
      discoveries: const [],
      serverTime: now,
    ),
  );
}

Widget _host(MergeBody body) =>
    MaterialApp(theme: lumeLightTheme(), home: body);

void main() {
  testWidgets('tapping an order reports its id', (tester) async {
    final tapped = <String>[];
    await tester.pumpWidget(
      _host(
        MergeBody(state: _ready(), onBack: () {}, onOrderPressed: tapped.add),
      ),
    );

    await tester.tap(find.text('Marina'));

    expect(tapped, ['o1']);
  });

  testWidgets('while delivering, the notice shows and orders are off', (
    tester,
  ) async {
    final tapped = <String>[];
    await tester.pumpWidget(
      _host(
        MergeBody(
          state: _ready(
            delivery: const MergeDeliveryState(
              status: MergeDeliveryStatus.delivering,
              orderId: 'o1',
            ),
          ),
          onBack: () {},
          onOrderPressed: tapped.add,
        ),
      ),
    );

    expect(find.text(mergeDeliveryDelivering), findsOneWidget);
    await tester.tap(find.text('Marina'));
    expect(tapped, isEmpty);
  });

  for (final (status, message) in [
    (MergeDeliveryStatus.missingItems, mergeDeliveryMissingItems),
    (MergeDeliveryStatus.rejected, mergeDeliveryRejected),
    (MergeDeliveryStatus.failed, mergeDeliveryFailed),
  ]) {
    testWidgets('$status shows its message and can be dismissed', (
      tester,
    ) async {
      var dismissed = 0;
      await tester.pumpWidget(
        _host(
          MergeBody(
            state: _ready(
              delivery: MergeDeliveryState(status: status, orderId: 'o1'),
            ),
            onBack: () {},
            onDeliveryDismissed: () => dismissed++,
          ),
        ),
      );

      expect(find.text(message), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(dismissed, 1);
    });
  }

  testWidgets('idle shows no notice', (tester) async {
    await tester.pumpWidget(_host(MergeBody(state: _ready(), onBack: () {})));

    expect(find.text(mergeDeliveryDelivering), findsNothing);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });
}
