import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_generator_dock.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';

const _unlocked = [
  MergeGeneratorSlot(kind: MergeGeneratorKind.easel, unlocked: true),
  MergeGeneratorSlot(kind: MergeGeneratorKind.globe, unlocked: true),
];

const _globeLocked = [
  MergeGeneratorSlot(kind: MergeGeneratorKind.easel, unlocked: true),
  MergeGeneratorSlot(
    kind: MergeGeneratorKind.globe,
    unlocked: false,
    unlockHint: mergeGeneratorGlobeLockedHint,
  ),
];

Widget _host(Widget child) {
  return MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );
}

Matcher _enabled(bool value) {
  return containsSemantics(hasEnabledState: true, isEnabled: value);
}

SemanticsNode _node(WidgetTester tester, String label) {
  return tester.getSemantics(find.bySemanticsLabel(label));
}

void main() {
  group('MergeGeneratorDock', () {
    testWidgets('unlocked slots call onSpawn with their kind', (tester) async {
      final spawned = <MergeGeneratorKind>[];
      await tester.pumpWidget(
        _host(MergeGeneratorDock(slots: _unlocked, onSpawn: spawned.add)),
      );
      await tester.tap(find.text(mergeGeneratorEasel));
      await tester.tap(find.text(mergeGeneratorGlobe));
      expect(spawned, [MergeGeneratorKind.easel, MergeGeneratorKind.globe]);
    });

    testWidgets('a locked slot shows its hint and never spawns', (
      tester,
    ) async {
      final spawned = <MergeGeneratorKind>[];
      await tester.pumpWidget(
        _host(MergeGeneratorDock(slots: _globeLocked, onSpawn: spawned.add)),
      );
      expect(find.text(mergeGeneratorGlobeLockedHint), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      await tester.tap(find.text(mergeGeneratorGlobe));
      expect(spawned, isEmpty);
    });

    testWidgets('no energy disables unlocked slots and says why', (
      tester,
    ) async {
      final spawned = <MergeGeneratorKind>[];
      await tester.pumpWidget(
        _host(
          MergeGeneratorDock(
            slots: _unlocked,
            energyEmpty: true,
            onSpawn: spawned.add,
          ),
        ),
      );
      expect(find.text(mergeGeneratorNoEnergy), findsNWidgets(2));
      await tester.tap(find.text(mergeGeneratorEasel));
      expect(spawned, isEmpty);
    });

    testWidgets('a full board disables slots and wins over energy', (
      tester,
    ) async {
      final spawned = <MergeGeneratorKind>[];
      await tester.pumpWidget(
        _host(
          MergeGeneratorDock(
            slots: _unlocked,
            energyEmpty: true,
            boardFull: true,
            onSpawn: spawned.add,
          ),
        ),
      );
      expect(find.text(mergeGeneratorBoardFull), findsNWidgets(2));
      expect(find.text(mergeGeneratorNoEnergy), findsNothing);
      await tester.tap(find.text(mergeGeneratorGlobe));
      expect(spawned, isEmpty);
    });

    testWidgets('a locked slot keeps its hint when the board is full', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(MergeGeneratorDock(slots: _globeLocked, boardFull: true)),
      );
      expect(find.text(mergeGeneratorBoardFull), findsOneWidget);
      expect(find.text(mergeGeneratorGlobeLockedHint), findsOneWidget);
    });

    testWidgets('slots meet the minimum touch height', (tester) async {
      await tester.pumpWidget(
        _host(const MergeGeneratorDock(slots: _unlocked)),
      );
      final size = tester.getSize(find.byType(InkWell).first);
      expect(size.height, greaterThanOrEqualTo(AppSizes.touchComfort));
    });

    group('semantics', () {
      testWidgets('unlocked slots are enabled', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(MergeGeneratorDock(slots: _unlocked, onSpawn: (_) {})),
        );
        expect(_node(tester, mergeGeneratorEasel), _enabled(true));
        expect(_node(tester, mergeGeneratorGlobe), _enabled(true));
        handle.dispose();
      });

      testWidgets('no energy sets enabled false', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(
            MergeGeneratorDock(
              slots: _unlocked,
              energyEmpty: true,
              onSpawn: (_) {},
            ),
          ),
        );
        expect(_node(tester, mergeGeneratorEasel), _enabled(false));
        expect(_node(tester, mergeGeneratorGlobe), _enabled(false));
        handle.dispose();
      });

      testWidgets('a full board sets enabled false', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(
            MergeGeneratorDock(
              slots: _unlocked,
              boardFull: true,
              onSpawn: (_) {},
            ),
          ),
        );
        expect(_node(tester, mergeGeneratorEasel), _enabled(false));
        expect(_node(tester, mergeGeneratorGlobe), _enabled(false));
        handle.dispose();
      });

      testWidgets('a locked slot is disabled, an unlocked one is not', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(MergeGeneratorDock(slots: _globeLocked, onSpawn: (_) {})),
        );
        expect(_node(tester, mergeGeneratorEasel), _enabled(true));
        expect(_node(tester, mergeGeneratorGlobe), _enabled(false));
        handle.dispose();
      });
    });
  });
}
