// The namespaces mirror AppColors (PascalCase, const palette objects).
// ignore_for_file: constant_identifier_names, non_constant_identifier_names

import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/colors/colors.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';

/// Tokens for Lume Merge, built only from existing design system values.
///
/// Three groups, each reached through [AppMerge]:
/// - [AppMerge.Chain]: one accent per item chain.
/// - [AppMerge.level]: the marker shown on an item for levels 1 to 8.
/// - [AppMerge.cell]: the look of a board cell in each [MergeCellState].
///
/// The color values live in [AppColors.Merge], like every other palette; this
/// file adds the structure around them. Nothing is copied from the concept
/// board. Chain and level colors are the same in light and dark; cell colors
/// are read from the [ColorScheme] so they follow the theme.
abstract final class AppMerge {
  AppMerge._();

  static const Chain = _MergeChainPalette();

  /// Lowest and highest item level that has a marker.
  static const int minLevel = 1;
  static const int maxLevel = 8;

  /// Marker colors for [level], from [minLevel] to [maxLevel].
  ///
  /// Throws a [RangeError] outside that range, so a level with no marker is
  /// caught in development instead of drawing a wrong color.
  static MergeLevelMarker level(int level) {
    RangeError.checkValueInInterval(level, minLevel, maxLevel, 'level');
    final merge = AppColors.Merge;
    final (background, foreground) = switch (level) {
      1 => (merge.level1, merge.onLevelLight),
      2 => (merge.level2, merge.onLevelLight),
      3 => (merge.level3, merge.onLevelLight),
      4 => (merge.level4, merge.onLevelLight),
      5 => (merge.level5, merge.onLevelLight),
      6 => (merge.level6, merge.onLevelDeep),
      7 => (merge.level7, merge.onLevelLight),
      _ => (merge.level8, merge.onLevelDeep),
    };
    return MergeLevelMarker(background: background, foreground: foreground);
  }

  /// Accent of the chain a catalog item belongs to: Art for `renaissance` and
  /// `impressionism`, Geography for `europe` and `americas`. Null for a chain
  /// the catalog does not define yet.
  static MergeChainAccent? accentForChain(String chain) {
    return switch (chain) {
      'renaissance' || 'impressionism' => Chain.art,
      'europe' || 'americas' => Chain.geography,
      _ => null,
    };
  }

  /// Fill, border and opacity of a board cell in [state].
  static MergeCellStyle cell(ColorScheme scheme, MergeCellState state) {
    return switch (state) {
      MergeCellState.empty => MergeCellStyle(
        fill: scheme.surfaceContainerLow,
        border: scheme.outlineVariant,
        borderWidth: borderThin,
      ),
      MergeCellState.occupied => MergeCellStyle(
        fill: scheme.surfaceContainerLowest,
        border: scheme.outline,
        borderWidth: borderThin,
      ),
      MergeCellState.selected => MergeCellStyle(
        fill: scheme.primaryContainer,
        border: scheme.primary,
        borderWidth: borderThick,
      ),
      MergeCellState.dropTarget => MergeCellStyle(
        fill: scheme.secondaryContainer,
        border: scheme.secondary,
        borderWidth: borderThick,
      ),
      MergeCellState.locked => MergeCellStyle(
        fill: scheme.surfaceContainerHigh,
        border: scheme.outlineVariant,
        borderWidth: borderThin,
        opacity: lockedOpacity,
      ),
    };
  }

  /// Gap between two cells.
  static const double cellGap = AppSpacings.xs;

  /// Corner radius of a cell and of the tile inside it.
  static const double cellRadius = AppRadius.s;

  /// Border width of resting cells and of selected or drop target cells.
  static const double borderThin = 1;
  static const double borderThick = 2;

  /// Opacity of a [MergeCellState.locked] cell.
  static const double lockedOpacity = 0.5;

  /// Diameter of the level marker, and the marker inset from the tile corner.
  static const double levelMarkerSize = AppSpacings.l;
  static const double levelMarkerInset = AppSpacings.xs;
}

/// The state of one board cell.
enum MergeCellState { empty, occupied, selected, dropTarget, locked }

/// Colors of the level marker on an item.
@immutable
class MergeLevelMarker {
  const MergeLevelMarker({required this.background, required this.foreground});

  final Color background;
  final Color foreground;
}

/// How a board cell is drawn in one [MergeCellState].
@immutable
class MergeCellStyle {
  const MergeCellStyle({
    required this.fill,
    required this.border,
    required this.borderWidth,
    this.opacity = 1,
  });

  final Color fill;
  final Color border;
  final double borderWidth;
  final double opacity;
}

/// Accent of each item chain: the strong tone for markers and icons, and a
/// light tone for tile backgrounds.
@immutable
class MergeChainAccent {
  const MergeChainAccent({required this.accent, required this.container});

  final Color accent;
  final Color container;
}

class _MergeChainPalette {
  const _MergeChainPalette();

  /// Art chain.
  MergeChainAccent get art => MergeChainAccent(
    accent: AppColors.Merge.artAccent,
    container: AppColors.Merge.artContainer,
  );

  /// Geography chain.
  MergeChainAccent get geography => MergeChainAccent(
    accent: AppColors.Merge.geographyAccent,
    container: AppColors.Merge.geographyContainer,
  );
}
