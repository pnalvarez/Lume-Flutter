import 'package:flutter/foundation.dart';
import 'package:lume/common/strings/merge_strings.dart';

/// Where an activity of the checklist leads.
enum MergeRechargeDestination {
  /// The trails, on Home.
  trail,

  /// The minigames, on the Games Hub.
  game,
}

/// Wire names of the analytics events the checklist emits when a row opens
/// its activity.
abstract final class MergeRechargeAnalytics {
  const MergeRechargeAnalytics._();

  static const String toTrail = 'merge_to_trail';
  static const String toGame = 'merge_to_game';

  /// Parameter with the activity that was opened.
  static const String activityParam = 'activity';

  static String eventFor(MergeRechargeDestination destination) {
    return switch (destination) {
      MergeRechargeDestination.trail => toTrail,
      MergeRechargeDestination.game => toGame,
    };
  }
}

/// A learning activity that grants energy.
///
/// [ledgerReason] is the reason of the server's energy ledger for the grant,
/// and [reward] mirrors the energy it grants (the server's energy config is
/// the source of truth; the app never grants anything itself).
enum MergeRechargeActivity {
  cardRead(
    ledgerReason: 'learning:card_read',
    title: mergeRechargeCardRead,
    reward: 2,
    destination: MergeRechargeDestination.trail,
  ),
  submodule(
    ledgerReason: 'learning:submodule_completed',
    title: mergeRechargeSubmodule,
    reward: 10,
    destination: MergeRechargeDestination.trail,
  ),
  minigame(
    ledgerReason: 'learning:minigame_completed',
    title: mergeRechargeMinigame,
    reward: 5,
    destination: MergeRechargeDestination.game,
  ),
  dailyChallenge(
    ledgerReason: 'learning:daily_challenge_completed',
    title: mergeRechargeDailyChallenge,
    reward: 15,
    destination: MergeRechargeDestination.game,
  );

  const MergeRechargeActivity({
    required this.ledgerReason,
    required this.title,
    required this.reward,
    required this.destination,
  });

  final String ledgerReason;
  final String title;
  final int reward;
  final MergeRechargeDestination destination;
}

/// One row of the checklist, ready to draw.
@immutable
class MergeRechargeRowUi {
  const MergeRechargeRowUi({required this.activity, required this.done});

  final MergeRechargeActivity activity;

  /// Whether the server has already granted this activity's energy today.
  final bool done;

  String get title => activity.title;
  String get rewardText => mergeRechargeReward(activity.reward);
}
