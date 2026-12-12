import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_generator_dock.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _path = '[Lume]/[Merge]/Generator dock';

const _bothUnlocked = [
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

const _bothLocked = [
  MergeGeneratorSlot(
    kind: MergeGeneratorKind.easel,
    unlocked: false,
    unlockHint: mergeGeneratorEaselLockedHint,
  ),
  MergeGeneratorSlot(
    kind: MergeGeneratorKind.globe,
    unlocked: false,
    unlockHint: mergeGeneratorGlobeLockedHint,
  ),
];

Widget _dock(
  List<MergeGeneratorSlot> slots, {
  bool energyEmpty = false,
  bool boardFull = false,
}) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacings.l),
      child: MergeGeneratorDock(
        slots: slots,
        energyEmpty: energyEmpty,
        boardFull: boardFull,
        onSpawn: (_) {},
      ),
    ),
  );
}

@widgetbook.UseCase(path: _path, name: 'Unlocked', type: MergeGeneratorDock)
Widget mergeGeneratorDockUnlocked(BuildContext context) {
  return _dock(_bothUnlocked);
}

@widgetbook.UseCase(
  path: _path,
  name: 'Globe locked',
  type: MergeGeneratorDock,
)
Widget mergeGeneratorDockGlobeLocked(BuildContext context) {
  return _dock(_globeLocked);
}

@widgetbook.UseCase(path: _path, name: 'All locked', type: MergeGeneratorDock)
Widget mergeGeneratorDockAllLocked(BuildContext context) {
  return _dock(_bothLocked);
}

@widgetbook.UseCase(path: _path, name: 'No energy', type: MergeGeneratorDock)
Widget mergeGeneratorDockNoEnergy(BuildContext context) {
  return _dock(_bothUnlocked, energyEmpty: true);
}

@widgetbook.UseCase(path: _path, name: 'Board full', type: MergeGeneratorDock)
Widget mergeGeneratorDockBoardFull(BuildContext context) {
  return _dock(_bothUnlocked, boardFull: true);
}

@widgetbook.UseCase(path: _path, name: 'Playground', type: MergeGeneratorDock)
Widget mergeGeneratorDockPlayground(BuildContext context) {
  return _dock(
    _globeLocked,
    energyEmpty: context.knobs.boolean(label: 'Energy empty'),
    boardFull: context.knobs.boolean(label: 'Board full'),
  );
}
