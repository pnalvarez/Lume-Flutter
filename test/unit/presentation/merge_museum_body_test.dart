import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_body.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_state.dart';
import 'package:lume_design_system/molecules/buttons/lume_button.dart';
import 'package:lume_design_system/molecules/progress/lume_progress_bar.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

const _catalog = MergeCatalog(
  items: [],
  orders: [],
  museumStages: [
    MergeCatalogMuseumStage(
      stage: 1,
      name: 'Salão de Entrada',
      coinCost: 0,
      unlocks: ['generator:easel'],
    ),
    MergeCatalogMuseumStage(
      stage: 2,
      name: 'Galeria do Mundo',
      coinCost: 100,
      unlocks: ['generator:globe'],
    ),
    MergeCatalogMuseumStage(
      stage: 3,
      name: 'Ala da Pintura',
      coinCost: 250,
      unlocks: ['wing:painting'],
    ),
    MergeCatalogMuseumStage(
      stage: 4,
      name: 'Ala da História',
      coinCost: 500,
      unlocks: ['wing:history'],
    ),
    MergeCatalogMuseumStage(
      stage: 5,
      name: 'Grande Salão',
      coinCost: 900,
      unlocks: ['hall:grand'],
    ),
  ],
);

MergeMuseumState _ready({
  int stage = 1,
  int coins = 150,
  bool unlockFailed = false,
}) {
  final now = DateTime.utc(2026, 12, 12);
  return MergeMuseumState(
    status: MergeStatus.ready,
    catalog: _catalog,
    unlockFailed: unlockFailed,
    player: MergePlayerState(
      boardSnapshot: const {},
      energy: 10,
      energyMax: 100,
      energyUpdatedAt: now,
      energyRegenSeconds: 120,
      coins: coins,
      museumStage: stage,
      orders: const [],
      discoveries: const [],
      serverTime: now,
    ),
  );
}

Widget _host(MergeMuseumBody body) =>
    MaterialApp(theme: lumeLightTheme(), home: body);

Finder get _unlockButton =>
    find.widgetWithText(LumeButton, mergeMuseumUnlockAction);

void main() {
  testWidgets('ready shows the level, the five stages and what they unlock', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(MergeMuseumBody(state: _ready(), onBack: () {})),
    );

    expect(find.text(mergeMuseumTitle), findsOneWidget);
    expect(find.text(mergeMuseumLevelOf(1, 5)), findsOneWidget);
    expect(find.byType(LumeProgressBar), findsOneWidget);
    expect(find.text('Salão de Entrada'), findsOneWidget);
    expect(find.text('Galeria do Mundo'), findsOneWidget);
    expect(find.text(mergeMuseumUnlockGeneratorGlobe), findsOneWidget);
  });

  testWidgets('with enough coins the unlock action fires', (tester) async {
    var unlocked = 0;
    await tester.pumpWidget(
      _host(
        MergeMuseumBody(
          state: _ready(),
          onBack: () {},
          onUnlock: () => unlocked++,
        ),
      ),
    );

    await tester.tap(_unlockButton);

    expect(unlocked, 1);
  });

  testWidgets('without enough coins the action is off', (tester) async {
    var unlocked = 0;
    await tester.pumpWidget(
      _host(
        MergeMuseumBody(
          state: _ready(coins: 40),
          onBack: () {},
          onUnlock: () => unlocked++,
        ),
      ),
    );

    expect(find.text(mergeMuseumMissingCoins(60)), findsOneWidget);
    await tester.tap(_unlockButton, warnIfMissed: false);
    expect(unlocked, 0);
  });

  testWidgets('a complete museum has no unlock action', (tester) async {
    await tester.pumpWidget(
      _host(
        MergeMuseumBody(
          state: _ready(stage: 5, coins: 2000),
          onBack: () {},
          onUnlock: () {},
        ),
      ),
    );

    expect(find.text(mergeMuseumComplete), findsOneWidget);
    expect(_unlockButton, findsNothing);
  });

  testWidgets('a failed unlock shows the error', (tester) async {
    await tester.pumpWidget(
      _host(
        MergeMuseumBody(
          state: _ready(unlockFailed: true),
          onBack: () {},
          onUnlock: () {},
        ),
      ),
    );

    expect(find.text(mergeMuseumUnlockError), findsOneWidget);
  });

  testWidgets('loading shows no stages', (tester) async {
    await tester.pumpWidget(
      _host(MergeMuseumBody(state: const MergeMuseumState(), onBack: () {})),
    );

    expect(find.text('Salão de Entrada'), findsNothing);
  });

  testWidgets('offline shows the message and retries', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      _host(
        MergeMuseumBody(
          state: const MergeMuseumState(status: MergeStatus.offline),
          onBack: () {},
          onRetry: () => retried++,
        ),
      ),
    );

    expect(find.text(mergeOfflineTitle), findsOneWidget);
    await tester.tap(find.text(mergeRetry));
    expect(retried, 1);
  });

  testWidgets('error shows the message', (tester) async {
    await tester.pumpWidget(
      _host(
        MergeMuseumBody(
          state: const MergeMuseumState(status: MergeStatus.error),
          onBack: () {},
        ),
      ),
    );

    expect(find.text(mergeLoadError), findsOneWidget);
  });
}
