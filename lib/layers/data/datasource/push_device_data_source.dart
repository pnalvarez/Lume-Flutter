import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:lume/core/auth/auth_session_provider.dart';
import 'package:lume/core/device/device_timezone.dart';
import 'package:lume/core/device/system_settings.dart';
import 'package:lume/core/network/api_client.dart';
import 'package:lume/core/network/http_method.dart';
import 'package:lume/core/push/push_service.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';

abstract interface class IPushDeviceDataSource {
  Future<bool> requestPermission();

  Future<NotificationPermission> permission();

  Future<bool> isTeaserEnabled();

  Future<void> setTeaserEnabled(bool enabled);

  Future<void> openNotificationSettings();

  Future<bool> register();

  Future<void> unregister();

  /// Ends the sign-out window opened by [unregister] when the sign-out failed
  /// and the user is still signed in. Also emits on [watchTokenRefresh] so the
  /// device is registered again immediately.
  void cancelSignOut();

  Stream<void> watchTokenRefresh();

  Stream<int?> watchNotificationTaps();

  Stream<int?> watchForegroundPushes();

  /// Stops listening to auth session changes.
  Future<void> dispose();
}

@LazySingleton(as: IPushDeviceDataSource)
final class PushDeviceDataSource implements IPushDeviceDataSource {
  PushDeviceDataSource(
    this._apiClient,
    this._push,
    this._timezone,
    this._session,
    this._systemSettings,
  ) {
    _sessionSubscription = _session.changes.listen(
      (_) => _clearSigningOutIfDone(),
    );
  }

  final IApiClient _apiClient;
  final IPushService _push;
  final IDeviceTimezone _timezone;
  final IAuthSessionProvider _session;
  final ISystemSettings _systemSettings;

  static const _devicesEndpoint = 'push_devices';

  /// Last payload the server acknowledged, to skip redundant calls on resume.
  String? _lastSignature;
  String? _lastToken;

  /// Set by [unregister] so a concurrent [register] (resume, token refresh,
  /// auth change) cannot re-add the token while the user is signing out.
  /// Cleared once the session ends or a different user signs in.
  var _signingOut = false;
  String? _signingOutUserId;
  StreamSubscription<void>? _sessionSubscription;

  /// Fires after [cancelSignOut]; merged into [watchTokenRefresh].
  final _resync = StreamController<void>.broadcast();

  @override
  Future<bool> requestPermission() async {
    final status = await _push.requestPermission();
    return status == PushPermissionStatus.granted;
  }

  @override
  Future<NotificationPermission> permission() async {
    if (!_push.isSupported) return NotificationPermission.unsupported;
    return switch (await _push.permissionStatus()) {
      PushPermissionStatus.granted => NotificationPermission.granted,
      PushPermissionStatus.denied => NotificationPermission.denied,
      PushPermissionStatus.notDetermined =>
        NotificationPermission.notDetermined,
    };
  }

  @override
  Future<bool> isTeaserEnabled() async {
    final token = await _push.getToken();
    if (token == null || token.isEmpty) return false;
    final rows = await _apiClient.get<List<dynamic>>(
      endpoint: _devicesEndpoint,
      queryParameters: {
        'token': 'eq.$token',
        'select': 'notifications_enabled',
      },
    );
    if (rows.isEmpty) return false;
    final first = rows.first;
    return first is Map && first['notifications_enabled'] == true;
  }

  @override
  Future<void> setTeaserEnabled(bool enabled) async {
    final token = await _push.getToken();
    if (token == null || token.isEmpty) return;
    // Column-level grant: clients may only update notifications_enabled, on
    // their own rows (see 03_push_devices.sql).
    await _apiClient.request<Object?>(
      method: HttpMethod.patch,
      endpoint: _devicesEndpoint,
      queryParameters: {'token': 'eq.$token'},
      body: {'notifications_enabled': enabled},
    );
  }

  @override
  Future<void> openNotificationSettings() =>
      _systemSettings.openNotificationSettings();

  @override
  Future<bool> register() async {
    _clearSigningOutIfDone();
    if (_signingOut) return false;
    final userId = _session.userId;
    if (userId == null || !_push.isSupported) return false;
    if (await _push.permissionStatus() != PushPermissionStatus.granted) {
      return false;
    }
    final token = await _push.getToken();
    final timezone = await _timezone.current();
    if (token == null || token.isEmpty || timezone == null) return false;

    final signature = '$userId|$token|$timezone';
    if (signature == _lastSignature) return true;
    // The awaits above may have overlapped with a sign-out.
    if (_signingOut) return false;

    await _apiClient.rpc<Object?>(
      'register_push_device',
      params: {
        'p_token': token,
        'p_platform': _push.platform,
        'p_timezone': timezone,
      },
    );
    // Do not remember a registration that raced with a sign-out, so the next
    // login registers again.
    if (_signingOut) return false;
    _lastSignature = signature;
    _lastToken = token;
    return true;
  }

  @override
  Future<void> unregister() async {
    if (!_push.isSupported) return;
    _signingOut = true;
    _signingOutUserId = _session.userId;
    final token = _lastToken ?? await _push.getToken();
    _lastSignature = null;
    _lastToken = null;
    if (token == null || token.isEmpty) return;
    try {
      if (_session.hasSession) {
        await _apiClient.rpc<Object?>(
          'unregister_push_device',
          params: {'p_token': token},
        );
      }
    } finally {
      // Even if the server call failed, stop this device receiving pushes
      // addressed to the account that is signing out.
      await _push.deleteToken();
    }
  }

  @override
  void cancelSignOut() {
    _signingOut = false;
    _signingOutUserId = null;
    // unregister() already deleted the token, and refreshes that fired during
    // the window were dropped, so ask listeners to register again right away.
    if (!_resync.isClosed) _resync.add(null);
  }

  /// Ends the sign-out window once the session is gone, or once a different
  /// user is signed in (the next login). Same-user logins always pass through
  /// "no session" first, which is observed through [IAuthSessionProvider.changes].
  void _clearSigningOutIfDone() {
    if (!_signingOut) return;
    final userId = _session.userId;
    if (userId == null || userId != _signingOutUserId) {
      _signingOut = false;
      _signingOutUserId = null;
    }
  }

  @override
  @disposeMethod
  Future<void> dispose() async {
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    await _resync.close();
  }

  @override
  Stream<void> watchTokenRefresh() {
    // Token rotations plus the post-cancelSignOut resync request.
    late StreamController<void> controller;
    final subscriptions = <StreamSubscription<void>>[];
    controller = StreamController<void>(
      onListen: () {
        for (final source in [_push.onTokenRefresh, _resync.stream]) {
          subscriptions.add(
            source.listen(
              (_) => controller.add(null),
              onError: controller.addError,
            ),
          );
        }
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );
    return controller.stream;
  }

  @override
  Stream<int?> watchNotificationTaps() =>
      _push.onNotificationTap.map(_attemptOf);

  @override
  Stream<int?> watchForegroundPushes() =>
      _push.onForegroundMessage.map(_attemptOf);

  /// The `attempt` the Edge Function puts in the FCM data payload (a string).
  static int? _attemptOf(PushMessage message) {
    final attempt = int.tryParse('${message.data['attempt'] ?? ''}');
    return attempt != null && attempt >= 1 && attempt <= 3 ? attempt : null;
  }
}
