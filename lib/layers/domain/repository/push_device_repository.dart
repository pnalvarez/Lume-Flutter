import 'package:lume/layers/domain/models/push/notification_permission.dart';

/// Registers this device's FCM token and timezone for push notifications.
abstract interface class IPushDeviceRepository {
  /// Shows the OS permission prompt when needed; `true` when granted.
  Future<bool> requestPermission();

  /// Current OS permission, without prompting.
  Future<NotificationPermission> permission();

  /// Whether the daily teaser is on for this device (server preference).
  /// `false` when this device has no registered row.
  Future<bool> isTeaserEnabled();

  /// Stores the daily teaser preference for this device (the Settings toggle).
  Future<void> setTeaserEnabled(bool enabled);

  /// Opens the OS notification settings for this app.
  Future<void> openNotificationSettings();

  /// Upserts token, platform and timezone for the signed-in user.
  ///
  /// Never prompts. Returns `false` when nothing was sent (permission not
  /// granted, no token/timezone, no session) and `true` when the server row
  /// is up to date.
  Future<bool> registerCurrentDevice();

  /// Removes this device's token server-side and invalidates it locally.
  /// Must run while the user is still signed in.
  Future<void> unregisterCurrentDevice();

  /// Lets [registerCurrentDevice] work again after
  /// [unregisterCurrentDevice] when the sign-out itself failed and the user
  /// is still signed in. The next register call mints a fresh token.
  void cancelSignOut();

  /// Emits when the FCM token rotates.
  Stream<void> watchTokenRefresh();

  /// Emits when the user taps a push notification while the app is open in
  /// the background. The value is the push `attempt` (1 to 3), or `null`
  /// when the payload did not carry a valid one.
  Stream<int?> watchNotificationTaps();

  /// Emits when a push arrives while the app is in the foreground, with the
  /// same `attempt` semantics as [watchNotificationTaps].
  Stream<int?> watchForegroundPushes();
}
