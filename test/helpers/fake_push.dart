import 'dart:async';

import 'package:lume/core/device/device_timezone.dart';
import 'package:lume/core/push/push_service.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/repository/push_device_repository.dart';

import 'package:lume/core/device/system_settings.dart';

/// Controllable [IPushService] for unit tests.
class FakePushService implements IPushService {
  FakePushService({
    this.isSupported = true,
    this.platform = 'ios',
    this.status = PushPermissionStatus.granted,
    this.token = 'token-1',
  });

  @override
  bool isSupported;

  @override
  String platform;

  PushPermissionStatus status;
  String? token;
  var requestPermissionCalls = 0;
  var deleteTokenCalls = 0;

  final refresh = StreamController<String>.broadcast();
  final foreground = StreamController<PushMessage>.broadcast();
  final taps = StreamController<PushMessage>.broadcast();

  @override
  Future<PushPermissionStatus> permissionStatus() async => status;

  @override
  Future<PushPermissionStatus> requestPermission() async {
    requestPermissionCalls++;
    return status;
  }

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> deleteToken() async {
    deleteTokenCalls++;
    token = null;
  }

  @override
  Stream<String> get onTokenRefresh => refresh.stream;

  @override
  Stream<PushMessage> get onForegroundMessage => foreground.stream;

  @override
  Stream<PushMessage> get onNotificationTap => taps.stream;
}

class FakeDeviceTimezone implements IDeviceTimezone {
  FakeDeviceTimezone([this.timezone = 'America/Sao_Paulo']);

  String? timezone;

  @override
  Future<String?> current() async => timezone;
}

/// In-memory [IPushDeviceRepository] for use case / coordinator tests.
class FakePushDeviceRepository implements IPushDeviceRepository {
  var registerCalls = 0;
  var unregisterCalls = 0;
  var requestCalls = 0;
  var cancelSignOutCalls = 0;
  Object? unregisterError;
  final events = <String>[];

  NotificationPermission currentPermission = NotificationPermission.granted;
  bool teaserEnabled = false;
  bool registerResult = true;
  var openSettingsCalls = 0;

  /// What [permission] returns after [requestPermission] ran, when set.
  NotificationPermission? permissionAfterRequest;

  final refresh = StreamController<void>.broadcast();
  final taps = StreamController<int?>.broadcast();
  final foreground = StreamController<int?>.broadcast();

  @override
  Future<bool> requestPermission() async {
    requestCalls++;
    events.add('request');
    final next = permissionAfterRequest;
    if (next != null) currentPermission = next;
    return currentPermission == NotificationPermission.granted;
  }

  @override
  Future<NotificationPermission> permission() async => currentPermission;

  @override
  Future<bool> isTeaserEnabled() async => teaserEnabled;

  @override
  Future<void> setTeaserEnabled(bool enabled) async {
    events.add('teaser:$enabled');
    teaserEnabled = enabled;
  }

  @override
  Future<void> openNotificationSettings() async => openSettingsCalls++;

  @override
  Future<bool> registerCurrentDevice() async {
    registerCalls++;
    events.add('register');
    return registerResult;
  }

  @override
  Future<void> unregisterCurrentDevice() async {
    unregisterCalls++;
    events.add('unregister');
    final error = unregisterError;
    if (error != null) throw error;
  }

  @override
  void cancelSignOut() {
    cancelSignOutCalls++;
    events.add('cancelSignOut');
  }

  @override
  Stream<void> watchTokenRefresh() => refresh.stream;

  @override
  Stream<int?> watchNotificationTaps() => taps.stream;

  @override
  Stream<int?> watchForegroundPushes() => foreground.stream;
}

class FakeSystemSettings implements ISystemSettings {
  var openCalls = 0;

  @override
  Future<void> openNotificationSettings() async => openCalls++;
}
