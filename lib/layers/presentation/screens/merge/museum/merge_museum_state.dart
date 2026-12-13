import 'package:flutter/foundation.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

/// Where a museum stage is for the player.
enum MergeMuseumStageStatus {
  /// Already bought.
  reached,

  /// The stage right after the current one: the one to buy next.
  next,

  /// Further ahead than the next stage.
  locked,
}

/// What the screen draws for one museum stage.
@immutable
class MergeMuseumStageUi {
  const MergeMuseumStageUi({
    required this.stage,
    required this.name,
    required this.coinCost,
    required this.unlockLabels,
    required this.status,
  });

  final int stage;
  final String name;
  final int coinCost;

  /// What the stage unlocks, as player-facing text.
  final List<String> unlockLabels;
  final MergeMuseumStageStatus status;

  bool get isReached => status == MergeMuseumStageStatus.reached;
  bool get isNext => status == MergeMuseumStageStatus.next;
}

@immutable
final class MergeMuseumState {
  const MergeMuseumState({
    this.status = MergeStatus.loading,
    this.player,
    this.catalog,
    this.unlocking = false,
    this.unlockFailed = false,
  });

  /// The museum shows this many stages.
  static const int maxVisibleStages = 5;

  final MergeStatus status;

  /// Server state of the player. Null until the first load succeeds.
  final MergePlayerState? player;

  /// Orders, items and museum stages. Null until the first load succeeds.
  final MergeCatalog? catalog;

  /// Whether a stage purchase is in flight.
  final bool unlocking;

  /// Whether the last purchase attempt failed.
  final bool unlockFailed;

  bool get isLoading => status == MergeStatus.loading;
  bool get isError => status == MergeStatus.error;
  bool get isOffline => status == MergeStatus.offline;

  /// Whether the museum can be drawn.
  bool get isReady =>
      status == MergeStatus.ready && player != null && catalog != null;

  int get coins => player?.coins ?? 0;

  /// The stage the player has reached; 0 before the first load.
  int get currentStage => player?.museumStage ?? 0;

  /// Catalog stages in order, cut to [maxVisibleStages].
  List<MergeCatalogMuseumStage> get _visibleStages {
    final all = [...?catalog?.museumStages]
      ..sort((a, b) => a.stage.compareTo(b.stage));
    return all.take(maxVisibleStages).toList();
  }

  int get stageCount => _visibleStages.length;

  /// The stages with their status, in order.
  List<MergeMuseumStageUi> get stages {
    final current = currentStage;
    final visible = _visibleStages;
    final nextIndex = visible.indexWhere((stage) => stage.stage > current);
    return [
      for (var i = 0; i < visible.length; i++)
        MergeMuseumStageUi(
          stage: visible[i].stage,
          name: visible[i].name,
          coinCost: visible[i].coinCost,
          unlockLabels: unlockLabelsOf(visible[i].unlocks),
          status: visible[i].stage <= current
              ? MergeMuseumStageStatus.reached
              : i == nextIndex
              ? MergeMuseumStageStatus.next
              : MergeMuseumStageStatus.locked,
        ),
    ];
  }

  /// The stage to buy next; null when the museum is complete.
  MergeMuseumStageUi? get nextStage {
    for (final stage in stages) {
      if (stage.isNext) return stage;
    }
    return null;
  }

  /// Share of the stages reached, from 0 to 1.
  double get progress {
    final total = stageCount;
    if (total == 0) return 0;
    return (currentStage / total).clamp(0.0, 1.0).toDouble();
  }

  /// Whether every visible stage is reached.
  bool get isComplete => isReady && stageCount > 0 && nextStage == null;

  /// Coins still missing to buy the next stage; 0 when there are enough.
  int get missingCoins {
    final next = nextStage;
    if (next == null) return 0;
    final missing = next.coinCost - coins;
    return missing > 0 ? missing : 0;
  }

  /// Whether the unlock action is on: there is a next stage, the coins cover
  /// it and no purchase is in flight.
  bool get canUnlock =>
      isReady && nextStage != null && missingCoins == 0 && !unlocking;

  /// Player-facing text for the catalog unlock [keys]. Keys the app does not
  /// know are left out.
  static List<String> unlockLabelsOf(List<String> keys) {
    const labels = {
      'generator:easel': mergeMuseumUnlockGeneratorEasel,
      'generator:globe': mergeMuseumUnlockGeneratorGlobe,
      'wing:painting': mergeMuseumUnlockWingPainting,
      'wing:history': mergeMuseumUnlockWingHistory,
      'hall:grand': mergeMuseumUnlockHallGrand,
    };
    return [
      for (final key in keys)
        if (labels[key] != null) labels[key]!,
    ];
  }

  MergeMuseumState copyWith({
    MergeStatus? status,
    MergePlayerState? player,
    MergeCatalog? catalog,
    bool? unlocking,
    bool? unlockFailed,
  }) {
    return MergeMuseumState(
      status: status ?? this.status,
      player: player ?? this.player,
      catalog: catalog ?? this.catalog,
      unlocking: unlocking ?? this.unlocking,
      unlockFailed: unlockFailed ?? this.unlockFailed,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MergeMuseumState &&
      other.status == status &&
      identical(other.player, player) &&
      identical(other.catalog, catalog) &&
      other.unlocking == unlocking &&
      other.unlockFailed == unlockFailed;

  @override
  int get hashCode =>
      Object.hash(status, player, catalog, unlocking, unlockFailed);
}
