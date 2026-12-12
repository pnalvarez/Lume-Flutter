import 'package:flutter/foundation.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_activity.dart';

@immutable
final class MergeRechargeState {
  const MergeRechargeState({
    this.status = MergeStatus.loading,
    this.player,
    this.openDestination,
  });

  final MergeStatus status;

  /// Server state of the player. Null until the first load succeeds.
  final MergePlayerState? player;

  /// Set when a row was tapped; cleared once the page opens it.
  final MergeRechargeDestination? openDestination;

  bool get isLoading => status == MergeStatus.loading;
  bool get isError => status == MergeStatus.error;
  bool get isOffline => status == MergeStatus.offline;

  /// Whether the progress and the checklist can be drawn.
  bool get isReady => status == MergeStatus.ready && player != null;

  int get energy => player?.energy ?? 0;
  int get energyMax => player?.energyMax ?? 0;

  bool get energyEmpty => energy <= 0;

  /// Whether the energy is at or above the cap.
  bool get energyFull => energyMax > 0 && energy >= energyMax;

  /// Energy as a share of the cap, in `[0, 1]`. Earned energy above the cap
  /// fills the bar and no more.
  double get progress {
    if (energyMax <= 0) return 0;
    return (energy / energyMax).clamp(0.0, 1.0);
  }

  /// The progress label, as in `0 de 100`.
  String get progressLabel => mergeRechargeProgress(energy, energyMax);

  /// What Luminho says on top of the screen.
  String get luminhoLine {
    if (energyEmpty) return mergeRechargeLineEmpty;
    if (energyFull) return mergeRechargeLineFull;
    return mergeRechargeLine;
  }

  /// The recommended activities, each ticked when the server's ledger has a
  /// grant for it today. The app never grants energy itself.
  List<MergeRechargeRowUi> get rows {
    final granted = player?.energyGrantedToday ?? const <String>[];
    return [
      for (final activity in MergeRechargeActivity.values)
        MergeRechargeRowUi(
          activity: activity,
          done: granted.contains(activity.ledgerReason),
        ),
    ];
  }

  MergeRechargeState copyWith({
    MergeStatus? status,
    MergePlayerState? player,
    MergeRechargeDestination? openDestination,
    bool clearOpenDestination = false,
  }) {
    return MergeRechargeState(
      status: status ?? this.status,
      player: player ?? this.player,
      openDestination: clearOpenDestination
          ? null
          : openDestination ?? this.openDestination,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MergeRechargeState &&
      other.status == status &&
      identical(other.player, player) &&
      other.openDestination == openDestination;

  @override
  int get hashCode => Object.hash(status, player, openDestination);
}
