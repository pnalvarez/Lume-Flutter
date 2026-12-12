import 'package:flutter/material.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_discovery_dialog.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

void _noop() {}

const _withTrail = MergeDiscoveryUi(
  itemId: 'renaissance-5',
  chain: 'renaissance',
  level: 5,
  name: 'Paleta de tintas',
  creatorOrPeriod: 'Renascimento italiano, séc. XV',
  curiosity:
      'Os pintores moíam pigmentos à mão e os misturavam com óleo, criando '
      'cada cor no próprio ateliê.',
  trailId: 1,
  submoduleId: 2,
);

const _withoutTrail = MergeDiscoveryUi(
  itemId: 'europe-3',
  chain: 'europe',
  level: 3,
  name: 'Coliseu',
  creatorOrPeriod: 'Roma antiga',
  curiosity: 'Podia receber cerca de cinquenta mil espectadores.',
);

Widget _host(MergeDiscoveryUi discovery) {
  return Scaffold(
    body: Center(
      child: MergeDiscoveryDialog(
        discovery: discovery,
        onLearnMore: _noop,
        onClose: _noop,
      ),
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge discovery',
  name: 'With related trail',
  type: MergeDiscoveryDialog,
)
Widget mergeDiscoveryWithTrail(BuildContext context) => _host(_withTrail);

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge discovery',
  name: 'No related trail',
  type: MergeDiscoveryDialog,
)
Widget mergeDiscoveryWithoutTrail(BuildContext context) =>
    _host(_withoutTrail);

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge discovery',
  name: 'Detail image failed to load',
  type: MergeDiscoveryDialog,
)
Widget mergeDiscoveryImageFailed(BuildContext context) {
  return _host(
    const MergeDiscoveryUi(
      itemId: 'renaissance-5',
      chain: 'renaissance',
      level: 5,
      name: 'Paleta de tintas',
      creatorOrPeriod: 'Renascimento italiano, séc. XV',
      curiosity: 'Os pintores moíam pigmentos à mão.',
      detailImageUrl: 'https://invalid.example/missing.png',
      trailId: 1,
    ),
  );
}
