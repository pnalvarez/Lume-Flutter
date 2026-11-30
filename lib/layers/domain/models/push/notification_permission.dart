/// OS notification permission, as the domain sees it.
enum NotificationPermission {
  granted,
  denied,

  /// Never asked: the system prompt can still be shown.
  notDetermined,

  /// This platform cannot receive pushes (web / desktop).
  unsupported,
}

/// What the Settings toggle for the daily teaser notification shows.
enum DailyTeaserStatus {
  enabled,
  disabled,

  /// Denied at the OS level: the app cannot turn it on, only the system
  /// settings can.
  blockedBySystem,

  /// Push is not available here: the toggle is hidden.
  unsupported,
}
