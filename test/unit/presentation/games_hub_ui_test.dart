import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/games_hub_strings.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/game/hub_game_domain.dart';
import 'package:lume/layers/presentation/screens/games/games_hub_body.dart';
import 'package:lume/layers/presentation/screens/games/games_hub_card_ui.dart';
import 'package:lume/layers/presentation/screens/games/games_hub_state.dart';
import 'package:lume/layers/presentation/screens/games/games_hub_ui.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_entry_items.dart';
import 'package:lume_design_system/molecules/loaders/display_as_loader.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

void main() {
  test('parseHexColor accepts RRGGBB', () {
    expect(parseHexColor('#F5A623'), const Color(0xFFF5A623));
  });

  test('parseHexColor rejects invalid values', () {
    expect(parseHexColor('F5A623'), isNull);
    expect(parseHexColor('#GGG'), isNull);
    expect(parseHexColor(''), isNull);
  });

  testWidgets('initial loading shows section and arcade shimmers', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lumeLightTheme(),
        home: GamesHubBody(
          state: const GamesHubState(),
          onRetry: () {},
          onGamePressed: (_) {},
          onArcadePressed: () {},
        ),
      ),
    );

    expect(find.byType(GamesHubLoadingList), findsOneWidget);
    expect(find.byType(DisplayAsLoader), findsNWidgets(7));
  });

  testWidgets('empty state centers alert and message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lumeLightTheme(),
        home: GamesHubBody(
          state: const GamesHubState(isInitialLoading: false),
          onRetry: () {},
          onGamePressed: (_) {},
          onArcadePressed: () {},
        ),
      ),
    );

    expect(find.byType(GamesHubEmptyState), findsOneWidget);
    expect(find.text(gamesHubEmpty), findsOneWidget);
  });

  testWidgets('hides arcade button when showArcade is false', (tester) async {
    const game = GamesHubCardUi(
      id: '1',
      slug: 'quiz_relampago',
      title: 'Quiz',
      description: 'Rápido',
      colorHex: '#F5A623',
      hubSection: HubSection.general,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: lumeLightTheme(),
        home: GamesHubBody(
          state: const GamesHubState(
            isInitialLoading: false,
            games: [game],
            showArcade: false,
          ),
          onRetry: () {},
          onGamePressed: (_) {},
          onArcadePressed: () {},
        ),
      ),
    );

    expect(find.byType(GamesHubArcadeButton), findsNothing);
    expect(find.text(gamesHubSectionGeneral), findsOneWidget);
  });

  group('Lume Merge tile', () {
    const game = GamesHubCardUi(
      id: '1',
      slug: 'quiz_relampago',
      title: 'Quiz',
      description: 'Rápido',
      colorHex: '#F5A623',
      hubSection: HubSection.general,
    );

    Future<void> pump(
      WidgetTester tester, {
      required bool showMerge,
      VoidCallback? onMerge,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          theme: lumeLightTheme(),
          home: GamesHubBody(
            state: GamesHubState(
              isInitialLoading: false,
              games: const [game],
              showMerge: showMerge,
            ),
            onRetry: () {},
            onGamePressed: (_) {},
            onArcadePressed: () {},
            onMergePressed: onMerge,
          ),
        ),
      );
    }

    testWidgets('shows the tile and opens Merge when the flag is on', (
      tester,
    ) async {
      var taps = 0;
      await pump(tester, showMerge: true, onMerge: () => taps++);
      expect(find.byType(MergeHubTile), findsOneWidget);
      expect(find.text(mergeHubTileTitle), findsOneWidget);
      await tester.tap(find.text(mergeHubTileTitle));
      expect(taps, 1);
    });

    testWidgets('shows nothing when the flag is off', (tester) async {
      await pump(tester, showMerge: false);
      expect(find.byType(MergeHubTile), findsNothing);
      expect(find.text(mergeHubTileTitle), findsNothing);
    });
  });
}
