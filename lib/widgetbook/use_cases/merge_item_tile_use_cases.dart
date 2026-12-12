import 'package:flutter/material.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_tile.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _chains = ['renaissance', 'impressionism', 'europe', 'americas'];
const _tileSize = 72.0;

Widget _tile(String chain, int level, MergeItemTileState state) {
  return SizedBox(
    width: _tileSize,
    height: _tileSize,
    child: MergeItemTile(
      chain: chain,
      level: level,
      state: state,
      onTap: () {},
    ),
  );
}

Widget _stateUseCase(MergeItemTileState state) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacings.l),
      child: _tile('renaissance', 3, state),
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Item tile',
  name: 'Idle',
  type: MergeItemTile,
)
Widget mergeItemTileIdle(BuildContext context) {
  return _stateUseCase(MergeItemTileState.idle);
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Item tile',
  name: 'Selected',
  type: MergeItemTile,
)
Widget mergeItemTileSelected(BuildContext context) {
  return _stateUseCase(MergeItemTileState.selected);
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Item tile',
  name: 'Merge ready',
  type: MergeItemTile,
)
Widget mergeItemTileMergeReady(BuildContext context) {
  return _stateUseCase(MergeItemTileState.mergeReady);
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Item tile',
  name: 'Dragging',
  type: MergeItemTile,
)
Widget mergeItemTileDragging(BuildContext context) {
  return _stateUseCase(MergeItemTileState.dragging);
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Item tile',
  name: 'All levels and chains',
  type: MergeItemTile,
)
Widget mergeItemTileAllLevels(BuildContext context) {
  return ListView(
    padding: const EdgeInsets.all(AppSpacings.m),
    children: [for (final chain in _chains) _ChainRow(chain: chain)],
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Item tile',
  name: 'All states',
  type: MergeItemTile,
)
Widget mergeItemTileAllStates(BuildContext context) {
  return ListView(
    padding: const EdgeInsets.all(AppSpacings.m),
    children: [
      for (final state in MergeItemTileState.values) _StateRow(state: state),
    ],
  );
}

class _ChainRow extends StatelessWidget {
  const _ChainRow({required this.chain});

  final String chain;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacings.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(chain, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: AppSpacings.xs),
          Wrap(
            spacing: AppSpacings.xs,
            runSpacing: AppSpacings.xs,
            children: [
              for (var l = AppMerge.minLevel; l <= AppMerge.maxLevel; l++)
                _tile(chain, l, MergeItemTileState.idle),
            ],
          ),
        ],
      ),
    );
  }
}

class _StateRow extends StatelessWidget {
  const _StateRow({required this.state});

  final MergeItemTileState state;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacings.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(state.name, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: AppSpacings.xs),
          Wrap(
            spacing: AppSpacings.m,
            runSpacing: AppSpacings.m,
            children: [for (final chain in _chains) _tile(chain, 5, state)],
          ),
        ],
      ),
    );
  }
}
