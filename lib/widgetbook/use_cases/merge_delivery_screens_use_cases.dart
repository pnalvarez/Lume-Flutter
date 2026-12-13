import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_delivery_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_delivery_dialog.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _screenPath = '[Lume]/[Screens]/Merge delivery';

void _noop() {}

void _noopId(String _) {}

const _catalog = MergeCatalog(
  items: [],
  orders: [
    MergeCatalogOrder(
      id: 'order-1',
      slug: 'order-1',
      character: 'Marina',
      text: 'Preciso de duas peças para a nova sala.',
      requiredItems: [
        MergeItemRef(chain: 'renaissance', level: 2),
        MergeItemRef(chain: 'renaissance', level: 2),
      ],
      coinReward: 40,
      minMuseumStage: 1,
    ),
    MergeCatalogOrder(
      id: 'order-2',
      slug: 'order-2',
      character: 'Otto',
      text: 'Uma peça para a vitrine do mapa.',
      requiredItems: [MergeItemRef(chain: 'europe', level: 3)],
      coinReward: 60,
      minMuseumStage: 1,
    ),
  ],
  museumStages: [],
);

const _reaction = MergeDeliveryReaction(
  character: 'Marina',
  line: mergeDeliveryReactionLine,
  coinsAwarded: 40,
  itemName: 'Esboço',
  curiosity: 'Mestres do Renascimento faziam esboços antes da obra final.',
);

MergeState _ready(MergeDeliveryState delivery) {
  final now = DateTime(2026, 12, 12);
  const items = {
    3: ('renaissance', 2),
    10: ('renaissance', 2),
    11: ('europe', 1),
    24: ('impressionism', 4),
    45: ('europe', 3),
  };
  return MergeState(
    status: MergeStatus.ready,
    catalog: _catalog,
    delivery: delivery,
    player: MergePlayerState(
      boardSnapshot: {
        'version': 1,
        'cells': [
          for (var i = 0; i < MergeBoard.cellCount; i++)
            items.containsKey(i)
                ? {'chain': items[i]!.$1, 'level': items[i]!.$2}
                : null,
        ],
      },
      energy: 62,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: 120,
      museumStage: 1,
      unlocks: const ['generator:easel'],
      orders: [
        MergePlayerOrder(
          orderId: 'order-1',
          status: MergeOrderStatus.active,
          assignedAt: now,
        ),
        MergePlayerOrder(
          orderId: 'order-2',
          status: MergeOrderStatus.active,
          assignedAt: now,
        ),
      ],
      discoveries: const [],
      serverTime: now,
    ),
  );
}

Widget _body(MergeDeliveryState delivery) {
  return MergeBody(
    state: _ready(delivery),
    onBack: _noop,
    onOrderPressed: _noopId,
    onDeliveryDismissed: _noop,
  );
}

@widgetbook.UseCase(path: _screenPath, name: 'Delivering', type: MergeBody)
Widget mergeDeliveryDelivering(BuildContext context) {
  return _body(
    const MergeDeliveryState(
      status: MergeDeliveryStatus.delivering,
      orderId: 'order-2',
    ),
  );
}

@widgetbook.UseCase(path: _screenPath, name: 'Missing items', type: MergeBody)
Widget mergeDeliveryMissingItemsCase(BuildContext context) {
  return _body(
    const MergeDeliveryState(
      status: MergeDeliveryStatus.missingItems,
      orderId: 'order-1',
    ),
  );
}

@widgetbook.UseCase(
  path: _screenPath,
  name: 'Rejected delivery',
  type: MergeBody,
)
Widget mergeDeliveryRejectedCase(BuildContext context) {
  return _body(
    const MergeDeliveryState(
      status: MergeDeliveryStatus.rejected,
      orderId: 'order-2',
    ),
  );
}

@widgetbook.UseCase(path: _screenPath, name: 'Error', type: MergeBody)
Widget mergeDeliveryFailedCase(BuildContext context) {
  return _body(
    const MergeDeliveryState(
      status: MergeDeliveryStatus.failed,
      orderId: 'order-2',
    ),
  );
}

@widgetbook.UseCase(
  path: _screenPath,
  name: 'Reaction dialog',
  type: MergeDeliveryDialog,
)
Widget mergeDeliveryDialogCase(BuildContext context) {
  return const MergeDeliveryDialog(reaction: _reaction, onClose: _noop);
}

@widgetbook.UseCase(
  path: _screenPath,
  name: 'Reaction dialog - no curiosity',
  type: MergeDeliveryDialog,
)
Widget mergeDeliveryDialogNoCuriosityCase(BuildContext context) {
  return const MergeDeliveryDialog(
    reaction: MergeDeliveryReaction(
      character: 'Otto',
      line: mergeDeliveryReactionLine,
      coinsAwarded: 60,
    ),
    onClose: _noop,
  );
}
