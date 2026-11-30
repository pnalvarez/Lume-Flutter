import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:lume/core/analytics/curiosity_analytics.dart';
import 'package:lume/layers/domain/usecases/register_push_device.dart';
import 'package:lume/layers/domain/usecases/watch_foreground_pushes.dart';
import 'package:lume/layers/domain/usecases/watch_push_notification_taps.dart';
import 'package:lume/layers/domain/usecases/watch_push_token_refresh.dart';

/// App-level wiring for push notifications (no UI).
///
/// - Registers the device once a session exists and permission is granted
///   (the permission itself is asked by the Home pre-permission dialog).
/// - Re-registers when the FCM token rotates and when the app returns to the
///   foreground (picks up a changed device timezone).
/// - Does nothing at all while the `daily_curiosity_enabled` flag is off.
/// - Opens Home when a notification is tapped.
/// - Reports `push_received` / `push_opened` (with the push `attempt`).
///
/// Logout removal lives in the `SignOut` use case (it needs the live JWT).
class PushCoordinator with WidgetsBindingObserver {
  PushCoordinator({
    required IRegisterPushDevice registerPushDevice,
    required IWatchPushTokenRefresh watchTokenRefresh,
    required IWatchPushNotificationTaps watchNotificationTaps,
    required IWatchForegroundPushes watchForegroundPushes,
    required ICuriosityAnalytics analytics,
    required Stream<void> authSessionChanges,
    required bool Function() hasSession,
    required bool Function() isFeatureEnabled,
    required VoidCallback onOpenHome,
  }) : _register = registerPushDevice,
       _watchTokenRefresh = watchTokenRefresh,
       _watchNotificationTaps = watchNotificationTaps,
       _watchForegroundPushes = watchForegroundPushes,
       _analytics = analytics,
       _authSessionChanges = authSessionChanges,
       _hasSession = hasSession,
       _isFeatureEnabled = isFeatureEnabled,
       _onOpenHome = onOpenHome;

  final IRegisterPushDevice _register;
  final IWatchPushTokenRefresh _watchTokenRefresh;
  final IWatchPushNotificationTaps _watchNotificationTaps;
  final IWatchForegroundPushes _watchForegroundPushes;
  final ICuriosityAnalytics _analytics;
  final Stream<void> _authSessionChanges;
  final bool Function() _hasSession;
  final bool Function() _isFeatureEnabled;
  final VoidCallback _onOpenHome;

  final _subscriptions = <StreamSubscription<void>>[];
  Future<void> _queue = Future<void>.value();
  var _started = false;

  void start() {
    if (_started) return;
    _started = true;
    _subscriptions
      ..add(_authSessionChanges.listen((_) => _sync()))
      ..add(_watchTokenRefresh().listen((_) => _sync()))
      ..add(
        _watchNotificationTaps().listen((attempt) {
          if (!_isFeatureEnabled()) return;
          _analytics.pushOpened(attempt: attempt);
          _onOpenHome();
        }),
      )
      ..add(
        _watchForegroundPushes().listen((attempt) {
          if (_isFeatureEnabled()) _analytics.pushReceived(attempt: attempt);
        }),
      );
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  Future<void> dispose() async {
    WidgetsBinding.instance.removeObserver(this);
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _started = false;
  }

  /// Serialized so overlapping triggers (login + token + resume) never race.
  Future<void> _sync() {
    return _queue = _queue.then((_) async {
      if (!_hasSession() || !_isFeatureEnabled()) return;
      try {
        await _register();
      } on Object catch (error, stack) {
        debugPrint('Push registration failed: $error\n$stack');
      }
    });
  }
}
