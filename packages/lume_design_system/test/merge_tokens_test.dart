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

    test('markers use colors that already exist in AppColors', () {
      final palette = AppColors.Extra;
      final known = {
        palette.slate,
        palette.sky,
        palette.teal,
        palette.mint,
        palette.amber,
        palette.pinkDeep,
        palette.violet,
        palette.rose,
      };
      for (var l = 1; l <= 8; l++) {
        expect(known, contains(AppMerge.level(l).background));
      }
      expect(AppMerge.level(1).foreground, AppColors.Surface.onSurface);
      expect(AppMerge.level(6).foreground, AppColors.Primary.onPrimary);
    });
  });

  group('AppMerge.Chain', () {
    test('chains are told apart by their accent', () {
      expect(
        AppMerge.Chain.art.accent,
        isNot(AppMerge.Chain.geography.accent),
      );
    });

    test('accents come from AppColors', () {
      expect(AppMerge.Chain.art.accent, AppColors.Extra.violet);
      expect(AppMerge.Chain.art.container, AppColors.Extra.purpleLight);
      expect(AppMerge.Chain.geography.accent, AppColors.Extra.mint);
      expect(AppMerge.Chain.geography.container, AppColors.Extra.tealLight);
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
        final looks = {
          for (final state in MergeCellState.values)
            (
              AppMerge.cell(scheme, state).fill,
              AppMerge.cell(scheme, state).border,
              AppMerge.cell(scheme, state).borderWidth,
            ),
        };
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
