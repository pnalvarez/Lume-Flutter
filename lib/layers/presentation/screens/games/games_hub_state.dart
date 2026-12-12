import 'package:flutter/foundation.dart';
import 'package:lume/layers/domain/models/game/hub_game_domain.dart';
import 'package:lume/layers/domain/models/game/visual_choice_game_config.dart';
import 'package:lume/layers/domain/models/game/visual_choice_game_round.dart';
import 'package:lume/layers/presentation/screens/games/game_round.dart';
import 'package:lume/layers/presentation/screens/games/games_hub_card_ui.dart';

@immutable
final class GamesHubState {
  const GamesHubState({
    this.isInitialLoading = true,
    this.isLoadingGame = false,
    this.games = const [],
    this.initialErrorMessage,
    this.gameRoundErrorMessage,
    this.openPlayRounds,
    this.openMatchId,
    this.openGameSlug,
    this.openVisualRounds,
    this.openVisualConfig,
    this.openArcadeRounds,
    this.arcadeRecord = 0,
    this.showArcade = false,
    this.showMerge = false,
  });

  /// Catalog skeleton while hub games load.
  final bool isInitialLoading;

  /// Translucent overlay while a hub round is fetched.
  final bool isLoadingGame;

  final List<GamesHubCardUi> games;
  final String? initialErrorMessage;
  final String? gameRoundErrorMessage;

  /// Set after a successful round fetch; cleared when navigation is handled.
  final List<GameRound>? openPlayRounds;

  /// Open `game_matches` id for [openPlayRounds]. Cleared with the rounds.
  final String? openMatchId;

  /// Catalog slug for [openPlayRounds] or [openVisualRounds].
  final String? openGameSlug;

  /// Set when the hub tile is a visual-choice game. Cleared with navigation.
  final List<VisualChoiceGameRound>? openVisualRounds;

  /// Config for [openVisualRounds] (slug + analytics events).
  final VisualChoiceGameConfig? openVisualConfig;

  /// Set after the arcade record and opening round load; cleared on navigation.
  final List<GameRound>? openArcadeRounds;

  /// Personal best handed to the arcade run that is about to start.
  final int arcadeRecord;

  /// Whether the Arcade CTA is shown (Remote Config `arcade_enabled`).
  final bool showArcade;

  /// Whether the Lume Merge tile is shown (Remote Config
  /// `lume_merge_enabled`).
  final bool showMerge;

  List<GamesHubCardUi> get generalGames => [
    for (final game in games)
      if (game.hubSection == HubSection.general) game,
  ];

  List<GamesHubCardUi> get visualGames => [
    for (final game in games)
      if (game.hubSection == HubSection.visual) game,
  ];

  GamesHubState copyWith({
    bool? isInitialLoading,
    bool? isLoadingGame,
    List<GamesHubCardUi>? games,
    String? initialErrorMessage,
    String? gameRoundErrorMessage,
    List<GameRound>? openPlayRounds,
    String? openMatchId,
    String? openGameSlug,
    List<VisualChoiceGameRound>? openVisualRounds,
    VisualChoiceGameConfig? openVisualConfig,
    List<GameRound>? openArcadeRounds,
    int? arcadeRecord,
    bool? showArcade,
    bool? showMerge,
    bool clearInitialError = false,
    bool clearGameRoundError = false,
    bool clearOpenPlayRounds = false,
    bool clearOpenVisualRounds = false,
    bool clearOpenArcadeRounds = false,
  }) {
    return GamesHubState(
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isLoadingGame: isLoadingGame ?? this.isLoadingGame,
      games: games ?? this.games,
      initialErrorMessage: clearInitialError
          ? null
          : initialErrorMessage ?? this.initialErrorMessage,
      gameRoundErrorMessage: clearGameRoundError
          ? null
          : gameRoundErrorMessage ?? this.gameRoundErrorMessage,
      openPlayRounds: clearOpenPlayRounds
          ? null
          : openPlayRounds ?? this.openPlayRounds,
      openMatchId: clearOpenPlayRounds || clearOpenVisualRounds
          ? null
          : openMatchId ?? this.openMatchId,
      openGameSlug: clearOpenPlayRounds || clearOpenVisualRounds
          ? null
          : openGameSlug ?? this.openGameSlug,
      openVisualRounds: clearOpenVisualRounds
          ? null
          : openVisualRounds ?? this.openVisualRounds,
      openVisualConfig: clearOpenVisualRounds
          ? null
          : openVisualConfig ?? this.openVisualConfig,
      openArcadeRounds: clearOpenArcadeRounds
          ? null
          : openArcadeRounds ?? this.openArcadeRounds,
      arcadeRecord: arcadeRecord ?? this.arcadeRecord,
      showArcade: showArcade ?? this.showArcade,
      showMerge: showMerge ?? this.showMerge,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GamesHubState &&
      other.isInitialLoading == isInitialLoading &&
      other.isLoadingGame == isLoadingGame &&
      listEquals(other.games, games) &&
      other.initialErrorMessage == initialErrorMessage &&
      other.gameRoundErrorMessage == gameRoundErrorMessage &&
      listEquals(other.openPlayRounds, openPlayRounds) &&
      other.openMatchId == openMatchId &&
      other.openGameSlug == openGameSlug &&
      listEquals(other.openVisualRounds, openVisualRounds) &&
      other.openVisualConfig == openVisualConfig &&
      listEquals(other.openArcadeRounds, openArcadeRounds) &&
      other.arcadeRecord == arcadeRecord &&
      other.showArcade == showArcade &&
      other.showMerge == showMerge;

  @override
  int get hashCode => Object.hash(
    isInitialLoading,
    isLoadingGame,
    Object.hashAll(games),
    initialErrorMessage,
    gameRoundErrorMessage,
    openPlayRounds == null ? null : Object.hashAll(openPlayRounds!),
    openMatchId,
    openGameSlug,
    openVisualRounds == null ? null : Object.hashAll(openVisualRounds!),
    openVisualConfig,
    openArcadeRounds == null ? null : Object.hashAll(openArcadeRounds!),
    arcadeRecord,
    showArcade,
    showMerge,
  );
}
