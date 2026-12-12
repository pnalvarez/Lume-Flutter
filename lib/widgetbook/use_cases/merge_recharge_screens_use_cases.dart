import 'package:flutter/material.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_body.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_state.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

void _noop() {}

const _path = '[Lume]/[Screens]/Merge recharge';

MergeRechargeState _ready({int energy = 0, List<String> granted = const []}) {
  final now = DateTime(2026, 12, 12);
  return MergeRechargeState(
    status: MergeStatus.ready,
    player: MergePlayerState(
      boardSnapshot: const {},
      energy: energy,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: 0,
      museumStage: 1,
      energyGrantedToday: granted,
      orders: const [],
      discoveries: const [],
      serverTime: now,
    ),
  );
}

@widgetbook.UseCase(path: _path, name: 'Loading', type: MergeRechargeBody)
Widget mergeRechargeBodyLoading(BuildContext context) {
  return const MergeRechargeBody(state: MergeRechargeState(), onBack: _noop);
}

@widgetbook.UseCase(path: _path, name: 'No energy', type: MergeRechargeBody)
Widget mergeRechargeBodyNoEnergy(BuildContext context) {
  return MergeRechargeBody(
    state: _ready(),
    onBack: _noop,
    onActivityPressed: (_) {},
  );
}

@widgetbook.UseCase(path: _path, name: 'Some done', type: MergeRechargeBody)
Widget mergeRechargeBodySomeDone(BuildContext context) {
  return MergeRechargeBody(
    state: _ready(
      energy: 12,
      granted: const ['learning:card_read', 'learning:minigame_completed'],
    ),
    onBack: _noop,
    onActivityPressed: (_) {},
  );
}

@widgetbook.UseCase(path: _path, name: 'All done', type: MergeRechargeBody)
Widget mergeRechargeBodyAllDone(BuildContext context) {
  return MergeRechargeBody(
    state: _ready(
      energy: 100,
      granted: const [
        'learning:card_read',
        'learning:submodule_completed',
        'learning:minigame_completed',
        'learning:daily_challenge_completed',
      ],
    ),
    onBack: _noop,
    onActivityPressed: (_) {},
  );
}

@widgetbook.UseCase(path: _path, name: 'Error', type: MergeRechargeBody)
Widget mergeRechargeBodyError(BuildContext context) {
  return const MergeRechargeBody(
    state: MergeRechargeState(status: MergeStatus.error),
    onBack: _noop,
    onRetry: _noop,
  );
}

@widgetbook.UseCase(path: _path, name: 'Offline', type: MergeRechargeBody)
Widget mergeRechargeBodyOffline(BuildContext context) {
  return const MergeRechargeBody(
    state: MergeRechargeState(status: MergeStatus.offline),
    onBack: _noop,
    onRetry: _noop,
  );
}
