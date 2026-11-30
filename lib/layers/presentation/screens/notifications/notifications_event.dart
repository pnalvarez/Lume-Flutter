import 'package:flutter/foundation.dart';

@immutable
sealed class NotificationsEvent {
  const NotificationsEvent();
}

final class NotificationsStarted extends NotificationsEvent {
  const NotificationsStarted();
}

/// The daily curiosity switch was flipped to [enabled].
final class NotificationsCuriosityToggled extends NotificationsEvent {
  const NotificationsCuriosityToggled({required this.enabled});

  final bool enabled;
}

/// "Abrir ajustes": send the user to the OS notification settings.
final class NotificationsOpenSettingsPressed extends NotificationsEvent {
  const NotificationsOpenSettingsPressed();
}

/// Re-reads the toggle state (e.g. after coming back from the OS settings).
final class NotificationsRefreshed extends NotificationsEvent {
  const NotificationsRefreshed();
}
