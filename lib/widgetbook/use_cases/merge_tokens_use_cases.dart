import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Tokens',
  name: 'Chain accents',
  type: _TokenSection,
)
Widget mergeChainAccents(BuildContext context) {
  return _TokenSection(
    title: 'Chain accents',
    child: Wrap(
      spacing: AppSpacings.m,
      runSpacing: AppSpacings.m,
      children: [
        _ChainSwatch(name: 'Art', accent: AppMerge.Chain.art),
        _ChainSwatch(name: 'Geography', accent: AppMerge.Chain.geography),
      ],
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Tokens',
  name: 'Level markers',
  type: _TokenSection,
)
Widget mergeLevelMarkers(BuildContext context) {
  return _TokenSection(
    title: 'Level markers 1 to 8',
    child: Wrap(
      spacing: AppSpacings.m,
      runSpacing: AppSpacings.m,
      children: [
        for (var level = AppMerge.minLevel; level <= AppMerge.maxLevel; level++)
          _LevelMarkerChip(level: level),
      ],
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Merge]/Tokens',
  name: 'Cell states',
  type: _TokenSection,
)
Widget mergeCellStates(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return _TokenSection(
    title: 'Board cell states',
    child: Wrap(
      spacing: AppSpacings.m,
      runSpacing: AppSpacings.m,
      children: [
        for (final state in MergeCellState.values)
          _CellSwatch(name: state.name, style: AppMerge.cell(scheme, state)),
      ],
    ),
  );
}

class _TokenSection extends StatelessWidget {
  const _TokenSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacings.xl2),
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacings.l),
          child,
        ],
      ),
    );
  }
}

class _ChainSwatch extends StatelessWidget {
  const _ChainSwatch({required this.name, required this.accent});

  final String name;
  final MergeChainAccent accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Square(color: accent.accent),
            const SizedBox(width: AppSpacings.xs),
            _Square(color: accent.container),
          ],
        ),
        const SizedBox(height: AppSpacings.xs),
        Text(name, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}

class _Square extends StatelessWidget {
  const _Square({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSpacings.xl4,
      height: AppSpacings.xl4,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppMerge.cellRadius),
      ),
    );
  }
}

class _LevelMarkerChip extends StatelessWidget {
  const _LevelMarkerChip({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final marker = AppMerge.level(level);
    return Container(
      width: AppMerge.levelMarkerSize + AppSpacings.s,
      height: AppMerge.levelMarkerSize + AppSpacings.s,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: marker.background,
        borderRadius: BorderRadius.circular(
          AppRadius.full(AppMerge.levelMarkerSize + AppSpacings.s),
        ),
      ),
      child: Text(
        '$level',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: marker.foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CellSwatch extends StatelessWidget {
  const _CellSwatch({required this.name, required this.style});

  final String name;
  final MergeCellStyle style;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: style.opacity,
          child: Container(
            width: AppSpacings.xl6,
            height: AppSpacings.xl6,
            decoration: BoxDecoration(
              color: style.fill,
              borderRadius: BorderRadius.circular(AppMerge.cellRadius),
              border: Border.all(
                color: style.border,
                width: style.borderWidth,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacings.xs),
        Text(name, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}
