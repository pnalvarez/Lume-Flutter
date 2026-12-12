import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_generator_dock.dart';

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
  return MaterialApp(home: Scaffold(body: Center(child: child)));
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
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });
}
