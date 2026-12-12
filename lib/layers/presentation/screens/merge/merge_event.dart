import 'package:flutter/foundation.dart';

@immutable
sealed class MergeEvent {
  const MergeEvent();
}

/// Opens the screen: loads the state and the catalog, then keeps watching
/// the player's state.
final class MergeStarted extends MergeEvent {
  const MergeStarted();
}

/// Tries the first load again after an error or while offline.
final class MergeRetried extends MergeEvent {
  const MergeRetried();
}

/// The player tapped the order [orderId] to deliver it.
final class MergeOrderDeliveryRequested extends MergeEvent {
  const MergeOrderDeliveryRequested(this.orderId);

  final String orderId;
}

/// The player closed the delivery reaction or the delivery notice.
final class MergeDeliveryDismissed extends MergeEvent {
  const MergeDeliveryDismissed();
}
