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
/// Colors are picked from [AppColors] and nothing is copied from the concept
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
    return _levelMarkers[level - 1];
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

  static const List<MergeLevelMarker> _levelMarkers = [
    MergeLevelMarker(background: Color(0xFF94A3B8), foreground: _dark),
    MergeLevelMarker(background: Color(0xFF60A5FA), foreground: _dark),
    MergeLevelMarker(background: Color(0xFFA8D4D4), foreground: _dark),
    MergeLevelMarker(background: Color(0xFF6EE7B7), foreground: _dark),
    MergeLevelMarker(background: Color(0xFFF5A623), foreground: _dark),
    MergeLevelMarker(background: Color(0xFFE85C7A), foreground: _light),
    MergeLevelMarker(background: Color(0xFFA78BFA), foreground: _dark),
    MergeLevelMarker(background: Color(0xFFE94560), foreground: _light),
  ];

  // Same values as AppColors.Surface.onSurface and
  // AppColors.Primary.onPrimary, kept const so the marker list can be const.
  static const Color _dark = Color(0xFF2A3A4E);
  static const Color _light = Color(0xFFFFFFFF);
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

@immutable
class _MergeChainPalette {
  const _MergeChainPalette();

  /// Art chain.
  final MergeChainAccent art = const MergeChainAccent(
    accent: Color(0xFFA78BFA),
    container: Color(0xFFEDEAF8),
  );

  /// Geography chain.
  final MergeChainAccent geography = const MergeChainAccent(
    accent: Color(0xFF6EE7B7),
    container: Color(0xFFE0F5F5),
  );
}
