import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_activity.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_body.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_state.dart';
import 'package:lume_design_system/molecules/progress/lume_progress_bar.dart';
import 'package:lume_design_system/molecules/tiles/checklist_row.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

MergeRechargeState _ready({
  int energy = 0,
  int energyMax = 100,
  List<String> granted = const [],
}) {
  final now = DateTime.utc(2026, 12, 12);
  return MergeRechargeState(
    status: MergeStatus.ready,
    player: MergePlayerState(
      boardSnapshot: const {},
      energy: energy,
      energyMax: energyMax,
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

Widget _host(MergeRechargeBody body) =>
    MaterialApp(theme: lumeLightTheme(), home: body);

void main() {
  group('MergeRechargeState', () {
    test('progress is energy over the cap, clamped to one', () {
      expect(_ready(energy: 25).progress, 0.25);
      expect(_ready(energy: 140).progress, 1.0);
      expect(_ready(energy: 5, energyMax: 0).progress, 0.0);
      expect(const MergeRechargeState().progress, 0.0);
    });

    test('luminho line follows the energy', () {
      expect(_ready().luminhoLine, mergeRechargeLineEmpty);
      expect(_ready(energy: 40).luminhoLine, mergeRechargeLine);
      expect(_ready(energy: 100).luminhoLine, mergeRechargeLineFull);
    });

    test('a row is done only when the ledger has its reason today', () {
      final rows = _ready(granted: const ['learning:minigame_completed']).rows;

      expect(rows.length, MergeRechargeActivity.values.length);
      for (final row in rows) {
        expect(row.done, row.activity == MergeRechargeActivity.minigame);
      }
    });

    test('rows carry the reward of the activity', () {
      final rows = _ready().rows;

      expect(rows.first.rewardText, '+2');
    });
  });

  testWidgets('ready state shows the line, progress and every activity', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(MergeRechargeBody(state: _ready(), onBack: () {})),
    );

    expect(find.text(mergeRechargeTitle), findsOneWidget);
    expect(find.text(mergeRechargeLineEmpty), findsOneWidget);
    expect(find.byType(LumeProgressBar), findsOneWidget);
    expect(find.text('0 de 100'), findsOneWidget);
    expect(find.byType(ChecklistRow), findsNWidgets(4));
    expect(find.text(mergeRechargeCardRead), findsOneWidget);
    expect(find.text('+15'), findsOneWidget);
  });

  testWidgets('granted activities are ticked', (tester) async {
    await tester.pumpWidget(
      _host(
        MergeRechargeBody(
          state: _ready(granted: const ['learning:card_read']),
          onBack: () {},
        ),
      ),
    );

    final rows = tester.widgetList<ChecklistRow>(find.byType(ChecklistRow));
    expect([for (final row in rows) row.done], [true, false, false, false]);
  });

  testWidgets('tapping a row reports its activity', (tester) async {
    final pressed = <MergeRechargeActivity>[];
    await tester.pumpWidget(
      _host(
        MergeRechargeBody(
          state: _ready(),
          onBack: () {},
          onActivityPressed: pressed.add,
        ),
      ),
    );

    await tester.tap(find.text(mergeRechargeSubmodule));

    expect(pressed, [MergeRechargeActivity.submodule]);
  });

  testWidgets('error state offers a retry', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      _host(
        MergeRechargeBody(
          state: const MergeRechargeState(status: MergeStatus.error),
          onBack: () {},
          onRetry: () => retried++,
        ),
      ),
    );

    expect(find.text(mergeLoadError), findsOneWidget);
    await tester.tap(find.text(mergeRetry));
    expect(retried, 1);
  });

  testWidgets('offline state explains the connection is needed', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        MergeRechargeBody(
          state: const MergeRechargeState(status: MergeStatus.offline),
          onBack: () {},
        ),
      ),
    );

    expect(find.text(mergeOfflineTitle), findsOneWidget);
    expect(find.text(mergeOfflineMessage), findsOneWidget);
  });

  testWidgets('loading state draws no checklist', (tester) async {
    await tester.pumpWidget(
      _host(
        MergeRechargeBody(state: const MergeRechargeState(), onBack: () {}),
      ),
    );

    expect(find.byType(ChecklistRow), findsNothing);
  });
}
