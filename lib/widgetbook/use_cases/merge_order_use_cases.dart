import 'package:flutter/material.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_order_card.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_order_strip.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _cardPath = '[Lume]/[Merge]/Order card';
const _stripPath = '[Lume]/[Merge]/Order strip';

const _inProgress = MergeOrderCardUi(
  id: 'order-1',
  character: 'Luminho',
  text: 'Preciso de um lápis para o meu desenho.',
  requirements: [
    MergeOrderRequirement(chain: 'renaissance', level: 1, have: 0, need: 1),
  ],
  coinReward: 30,
);

const _ready = MergeOrderCardUi(
  id: 'order-2',
  character: 'Dona Clara',
  text: 'Quero um mapa para a viagem.',
  requirements: [
    MergeOrderRequirement(chain: 'europe', level: 2, have: 1, need: 1),
  ],
  coinReward: 45,
);

const _several = MergeOrderCardUi(
  id: 'order-3',
  character: 'Professor Tadeu',
  text: 'Para a aula de hoje preciso de duas peças.',
  requirements: [
    MergeOrderRequirement(chain: 'renaissance', level: 3, have: 1, need: 2),
    MergeOrderRequirement(chain: 'europe', level: 1, have: 0, need: 1),
  ],
  coinReward: 120,
);

const _longText = MergeOrderCardUi(
  id: 'order-4',
  character: 'Maria Antonieta de Albuquerque e Souza',
  text:
      'Estou montando uma exposição sobre a pintura europeia e ainda me '
      'faltam várias peças para terminar o catálogo antes da inauguração, '
      'então qualquer ajuda é muito bem-vinda.',
  requirements: [
    MergeOrderRequirement(chain: 'impressionism', level: 4, have: 0, need: 1),
  ],
  coinReward: 9999,
);

Widget _card(MergeOrderCardUi order) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacings.l),
      child: SizedBox(
        width: 140,
        child: MergeOrderCard(order: order, onTap: () {}),
      ),
    ),
  );
}

Widget _strip(List<MergeOrderCardUi> orders) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacings.l),
      child: MergeOrderStrip(orders: orders, onOrderPressed: (_) {}),
    ),
  );
}

@widgetbook.UseCase(path: _cardPath, name: 'In progress', type: MergeOrderCard)
Widget mergeOrderCardInProgress(BuildContext context) {
  return _card(_inProgress);
}

@widgetbook.UseCase(path: _cardPath, name: 'Ready', type: MergeOrderCard)
Widget mergeOrderCardReady(BuildContext context) {
  return _card(_ready);
}

@widgetbook.UseCase(
  path: _cardPath,
  name: 'Several items',
  type: MergeOrderCard,
)
Widget mergeOrderCardSeveralItems(BuildContext context) {
  return _card(_several);
}

@widgetbook.UseCase(path: _cardPath, name: 'Long text', type: MergeOrderCard)
Widget mergeOrderCardLongText(BuildContext context) {
  return _card(_longText);
}

@widgetbook.UseCase(
  path: _stripPath,
  name: 'Three orders',
  type: MergeOrderStrip,
)
Widget mergeOrderStripThree(BuildContext context) {
  return _strip(const [_inProgress, _ready, _several]);
}

@widgetbook.UseCase(path: _stripPath, name: 'One order', type: MergeOrderStrip)
Widget mergeOrderStripOne(BuildContext context) {
  return _strip(const [_inProgress]);
}

@widgetbook.UseCase(path: _stripPath, name: 'Long text', type: MergeOrderStrip)
Widget mergeOrderStripLongText(BuildContext context) {
  return _strip(const [_longText, _ready, _inProgress]);
}

@widgetbook.UseCase(path: _stripPath, name: 'Playground', type: MergeOrderStrip)
Widget mergeOrderStripPlayground(BuildContext context) {
  final count = context.knobs.int.slider(
    label: 'Open orders',
    initialValue: 3,
    min: 0,
    max: 4,
  );
  const all = [_inProgress, _ready, _several, _longText];
  return _strip(all.take(count).toList());
}
