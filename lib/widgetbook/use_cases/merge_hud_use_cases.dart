import 'package:flutter/material.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_hud.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _path = '[Lume]/[Merge]/HUD';

Widget _hud({
  required int energy,
  required int coins,
  int energyCap = MergeHud.defaultEnergyCap,
}) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacings.l),
      child: MergeHud(
        energy: energy,
        coins: coins,
        energyCap: energyCap,
        onRechargePressed: () {},
      ),
    ),
  );
}

@widgetbook.UseCase(path: _path, name: 'Normal', type: MergeHud)
Widget mergeHudNormal(BuildContext context) {
  return _hud(energy: 64, coins: 120);
}

@widgetbook.UseCase(path: _path, name: 'Empty energy', type: MergeHud)
Widget mergeHudEmptyEnergy(BuildContext context) {
  return _hud(energy: 0, coins: 35);
}

@widgetbook.UseCase(path: _path, name: 'Over cap', type: MergeHud)
Widget mergeHudOverCap(BuildContext context) {
  return _hud(energy: 135, coins: 120);
}

@widgetbook.UseCase(path: _path, name: 'Large numbers', type: MergeHud)
Widget mergeHudLargeNumbers(BuildContext context) {
  return _hud(energy: 12345, coins: 9876543);
}

@widgetbook.UseCase(path: _path, name: 'Playground', type: MergeHud)
Widget mergeHudPlayground(BuildContext context) {
  return _hud(
    energy: context.knobs.int.slider(
      label: 'Energy',
      initialValue: 64,
      min: 0,
      max: 300,
    ),
    coins: context.knobs.int.slider(
      label: 'Coins',
      initialValue: 120,
      min: 0,
      max: 100000,
    ),
  );
}
