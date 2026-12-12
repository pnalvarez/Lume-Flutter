import 'package:flutter/foundation.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_activity.dart';

@immutable
sealed class MergeRechargeEvent {
  const MergeRechargeEvent();
}

/// Opens the screen: loads the player's state, then keeps watching it so a
/// grant made by the server ticks its row without a call from the app.
final class MergeRechargeStarted extends MergeRechargeEvent {
  const MergeRechargeStarted();
}

/// Tries the first load again after an error or while offline.
final class MergeRechargeRetried extends MergeRechargeEvent {
  const MergeRechargeRetried();
}

/// A row was tapped: log it and ask the page to open the activity.
final class MergeRechargeActivityPressed extends MergeRechargeEvent {
  const MergeRechargeActivityPressed(this.activity);

  final MergeRechargeActivity activity;
}

/// The page opened the activity the state asked for.
final class MergeRechargeDestinationHandled extends MergeRechargeEvent {
  const MergeRechargeDestinationHandled();
}
