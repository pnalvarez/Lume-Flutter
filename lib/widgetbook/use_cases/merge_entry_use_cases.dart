import 'package:flutter/material.dart';
import 'package:lume/layers/domain/models/game/hub_game_domain.dart';
import 'package:lume/layers/presentation/screens/games/games_hub_body.dart';
import 'package:lume/layers/presentation/screens/games/games_hub_card_ui.dart';
import 'package:lume/layers/presentation/screens/games/games_hub_state.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_entry_items.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_body.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_state.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

void _noop() {}
void _noopInt(int _) {}
void _noopString(String _) {}

const _entryPath = '[Lume]/[Merge]/Entry points';

const _sampleTrails = [
  HomeTrailCardUi(
    trailId: 1,
    title: 'Renascimento',
    emoji: '🎨',
    completedSubmodules: 2,
    totalSubmodules: 6,
    progressPercent: 33,
  ),
];

const _sampleGames = [
  GamesHubCardUi(
    id: '1',
    slug: 'quiz_relampago',
    title: 'Quiz Relâmpago',
    description: 'Responda rápido',
    colorHex: '#F5A623',
    hubSection: HubSection.general,
  ),
];

@widgetbook.UseCase(path: _entryPath, name: 'Home card', type: MergeHomeCard)
Widget mergeHomeCardUseCase(BuildContext context) {
  return const Center(
    child: Padding(
      padding: EdgeInsets.all(AppSpacings.l),
      child: MergeHomeCard(onPressed: _noop),
    ),
  );
}

@widgetbook.UseCase(
  path: _entryPath,
  name: 'Games Hub tile',
  type: MergeHubTile,
)
Widget mergeHubTileUseCase(BuildContext context) {
  return const Center(
    child: Padding(
      padding: EdgeInsets.all(AppSpacings.l),
      child: MergeHubTile(onPressed: _noop),
    ),
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Trail Home',
  name: 'Merge on',
  type: HomeBody,
)
Widget trailHomeMergeOn(BuildContext context) {
  return const HomeBody(
    state: HomeState(
      status: HomeStatus.ready,
      greetingName: 'Pedro',
      trails: _sampleTrails,
      showMerge: true,
    ),
    onRetry: _noop,
    onTrailPressed: _noopInt,
    onCuriosityPressed: _noop,
    onMergePressed: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Trail Home',
  name: 'Merge off',
  type: HomeBody,
)
Widget trailHomeMergeOff(BuildContext context) {
  return const HomeBody(
    state: HomeState(
      status: HomeStatus.ready,
      greetingName: 'Pedro',
      trails: _sampleTrails,
    ),
    onRetry: _noop,
    onTrailPressed: _noopInt,
    onCuriosityPressed: _noop,
    onMergePressed: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Games Hub',
  name: 'Merge on',
  type: GamesHubBody,
)
Widget gamesHubMergeOn(BuildContext context) {
  return const GamesHubBody(
    state: GamesHubState(
      isInitialLoading: false,
      games: _sampleGames,
      showMerge: true,
    ),
    onRetry: _noop,
    onGamePressed: _noopString,
    onArcadePressed: _noop,
    onMergePressed: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Games Hub',
  name: 'Merge off',
  type: GamesHubBody,
)
Widget gamesHubMergeOff(BuildContext context) {
  return const GamesHubBody(
    state: GamesHubState(isInitialLoading: false, games: _sampleGames),
    onRetry: _noop,
    onGamePressed: _noopString,
    onArcadePressed: _noop,
    onMergePressed: _noop,
  );
}
