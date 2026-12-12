import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/molecules/tiles/board_tile.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _tileSize = 72.0;

@widgetbook.UseCase(
  path: '[Lume]/[Components]/Board tile',
  name: 'States',
  type: BoardTile,
)
Widget boardTileStates(BuildContext context) {
  final colored = context.knobs.boolean(label: 'Accent', initialValue: true);
  final scheme = Theme.of(context).colorScheme;

  return Center(
    child: Wrap(
      spacing: AppSpacings.l,
      runSpacing: AppSpacings.l,
      children: [
        for (final state in BoardTileState.values)
          SizedBox(
            width: _tileSize,
            height: _tileSize,
            child: BoardTile(
              state: state,
              accent: colored ? scheme.tertiary : null,
              tint: colored ? scheme.tertiaryContainer : null,
              badge: const Text('3'),
              onTap: () {},
              child: const Icon(Icons.star_rounded),
            ),
          ),
      ],
    ),
  );
}
