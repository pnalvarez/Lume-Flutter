import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume_design_system/atoms/colors/colors.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('AppMerge.level', () {
    test('has a marker for every level from 1 to 8', () {
      for (var level = AppMerge.minLevel; level <= AppMerge.maxLevel; level++) {
        expect(() => AppMerge.level(level), returnsNormally);
      }
    });

    test('rejects levels outside 1 to 8', () {
      expect(() => AppMerge.level(0), throwsRangeError);
      expect(() => AppMerge.level(9), throwsRangeError);
    });

    test('every level has its own background', () {
      final backgrounds = {
        for (var l = 1; l <= 8; l++) AppMerge.level(l).background,
      };
      expect(backgrounds, hasLength(8));
    });

    test('text on a marker keeps at least 3:1 contrast', () {
      for (var l = 1; l <= 8; l++) {
        final marker = AppMerge.level(l);
        expect(
          _contrast(marker.background, marker.foreground),
          greaterThanOrEqualTo(3),
          reason: 'level $l',
        );
      }
    });

    test('marker colors match the palette they repeat', () {
      final extra = AppColors.Extra;
      final merge = AppColors.Merge;
      expect(merge.level1, extra.slate);
      expect(merge.level2, extra.sky);
      expect(merge.level3, extra.teal);
      expect(merge.level4, extra.mint);
      expect(merge.level5, extra.amber);
      expect(merge.level6, extra.pinkDeep);
      expect(merge.level7, extra.violet);
      expect(merge.level8, extra.rose);
      expect(merge.onLevelLight, AppColors.Surface.onSurface);
      expect(merge.onLevelDeep, AppColors.Primary.onPrimary);
    });

    test('markers read their colors from AppColors.Merge', () {
      expect(AppMerge.level(1).background, AppColors.Merge.level1);
      expect(AppMerge.level(6).foreground, AppColors.Merge.onLevelDeep);
      expect(AppMerge.level(8).background, AppColors.Merge.level8);
    });
  });

  group('AppMerge.Chain', () {
    test('chains are told apart by their accent', () {
      expect(AppMerge.Chain.art.accent, isNot(AppMerge.Chain.geography.accent));
    });

    test('accents come from AppColors.Merge', () {
      expect(AppMerge.Chain.art.accent, AppColors.Merge.artAccent);
      expect(AppMerge.Chain.art.container, AppColors.Merge.artContainer);
      expect(AppMerge.Chain.geography.accent, AppColors.Merge.geographyAccent);
    });

    test('Merge chain colors match the palette they repeat', () {
      expect(AppColors.Merge.artAccent, AppColors.Extra.violet);
      expect(AppColors.Merge.artContainer, AppColors.Extra.purpleLight);
      expect(AppColors.Merge.geographyAccent, AppColors.Extra.mint);
      expect(AppColors.Merge.geographyContainer, AppColors.Extra.tealLight);
    });
  });

  group('AppMerge.cell', () {
    for (final scheme in [
      AppColors.lightColorScheme,
      ColorScheme.fromSeed(
        seedColor: AppColors.Primary.primary,
        brightness: Brightness.dark,
      ),
    ]) {
      test('every state has a style (${scheme.brightness.name})', () {
        for (final state in MergeCellState.values) {
          final style = AppMerge.cell(scheme, state);
          expect(style.borderWidth, greaterThan(0));
          expect(style.opacity, inInclusiveRange(0, 1));
        }
      });

      test('states can be told apart (${scheme.brightness.name})', () {
        final looks = <String>{};
        for (final state in MergeCellState.values) {
          final style = AppMerge.cell(scheme, state);
          looks.add('${style.fill}|${style.border}|${style.borderWidth}');
        }
        expect(looks, hasLength(MergeCellState.values.length));
      });
    }

    test('only a locked cell is dimmed', () {
      final scheme = AppColors.lightColorScheme;
      for (final state in MergeCellState.values) {
        final opacity = AppMerge.cell(scheme, state).opacity;
        expect(
          opacity,
          state == MergeCellState.locked ? AppMerge.lockedOpacity : 1,
        );
      }
    });

    test('selected and drop target use the thick border', () {
      final scheme = AppColors.lightColorScheme;
      expect(
        AppMerge.cell(scheme, MergeCellState.selected).borderWidth,
        AppMerge.borderThick,
      );
      expect(
        AppMerge.cell(scheme, MergeCellState.dropTarget).borderWidth,
        AppMerge.borderThick,
      );
    });
  });
}
