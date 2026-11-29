import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/usecases/get_notification_permission.dart';
import 'package:lume/layers/domain/usecases/has_seen_push_prompt.dart';
import 'package:lume/layers/domain/usecases/mark_push_prompt_seen.dart';
import 'package:lume/layers/domain/usecases/register_push_device.dart';
import 'package:lume/layers/domain/usecases/request_push_permission.dart';

/// Shared in-memory state behind the Home pre-permission dialog use cases.
class FakePushPrompt {
  FakePushPrompt({
    this.seen = false,
    this.permission = NotificationPermission.notDetermined,
    this.grantOnRequest = true,
  });

  bool seen;
  NotificationPermission permission;
  bool grantOnRequest;
  Object? requestError;

  /// Ordered log: `mark`, `request`, `register`.
  final events = <String>[];

  late final IHasSeenPushPrompt hasSeen = _HasSeen(this);
  late final IMarkPushPromptSeen markSeen = _MarkSeen(this);
  late final IGetNotificationPermission getPermission = _GetPermission(this);
  late final IRequestPushPermission request = _Request(this);
  late final IRegisterPushDevice register = _Register(this);
}

class _HasSeen implements IHasSeenPushPrompt {
  _HasSeen(this._f);
  final FakePushPrompt _f;

  @override
  Future<bool> call() async => _f.seen;
}

class _MarkSeen implements IMarkPushPromptSeen {
  _MarkSeen(this._f);
  final FakePushPrompt _f;

  @override
  Future<void> call() async {
    _f.events.add('mark');
    _f.seen = true;
  }
}

class _GetPermission implements IGetNotificationPermission {
  _GetPermission(this._f);
  final FakePushPrompt _f;

  @override
  Future<NotificationPermission> call() async => _f.permission;
}

class _Request implements IRequestPushPermission {
  _Request(this._f);
  final FakePushPrompt _f;

  @override
  Future<bool> call() async {
    _f.events.add('request');
    final error = _f.requestError;
    if (error != null) throw error;
    return _f.grantOnRequest;
  }
}

class _Register implements IRegisterPushDevice {
  _Register(this._f);
  final FakePushPrompt _f;

  @override
  Future<bool> call() async {
    _f.events.add('register');
    return true;
  }
}
