import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/auth/auth_session.dart';
import 'package:lume/core/network/api_response.dart';
import 'package:lume/core/network/http_method.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/core/push/push_service.dart';
import 'package:lume/layers/data/datasource/push_device_data_source.dart';
import 'package:mockito/mockito.dart';

import '../../helpers/fake_auth_session_provider.dart';
import '../../helpers/fake_push.dart';
import '../../helpers/mocks.mocks.dart';

void main() {
  late MockIApiClient api;
  late FakePushService push;
  late FakeDeviceTimezone timezone;
  late FakeAuthSessionProvider session;
  late FakeSystemSettings settings;
  late PushDeviceDataSource sut;

  const snapshot = AuthSessionSnapshot(
    accessToken: 'jwt',
    userId: 'user-1',
    isEmailConfirmed: true,
  );

  setUp(() {
    api = MockIApiClient();
    push = FakePushService();
    timezone = FakeDeviceTimezone();
    session = FakeAuthSessionProvider(session: snapshot);
    settings = FakeSystemSettings();
    sut = PushDeviceDataSource(api, push, timezone, session, settings);
  });

  Map<String, Object?> lastParams(String rpc) {
    final captured = verify(
      api.rpc<Object?>(
        rpc,
        params: captureAnyNamed('params'),
        headers: anyNamed('headers'),
      ),
    ).captured;
    return Map<String, Object?>.from(captured.last as Map);
  }

  group('register', () {
    test(
      'sends token, platform and timezone when permission is granted',
      () async {
        expect(await sut.register(), isTrue);

        expect(lastParams('register_push_device'), {
          'p_token': 'token-1',
          'p_platform': 'ios',
          'p_timezone': 'America/Sao_Paulo',
        });
      },
    );

    test('does nothing without a session', () async {
      session.session = null;

      expect(await sut.register(), isFalse);
      verifyNever(
        api.rpc<Object?>(
          any,
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      );
    });

    test('does nothing when permission is not granted', () async {
      push.status = PushPermissionStatus.denied;

      expect(await sut.register(), isFalse);
      verifyNever(
        api.rpc<Object?>(
          any,
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      );
    });

    test('does nothing when token or timezone is unavailable', () async {
      push.token = null;
      expect(await sut.register(), isFalse);

      push.token = 'token-1';
      timezone.timezone = null;
      expect(await sut.register(), isFalse);

      verifyNever(
        api.rpc<Object?>(
          any,
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      );
    });

    test('does nothing on unsupported platforms', () async {
      push.isSupported = false;

      expect(await sut.register(), isFalse);
    });

    test(
      'skips the call when nothing changed, re-sends on a new timezone or token',
      () async {
        await sut.register();
        await sut.register();
        verify(
          api.rpc<Object?>(
            'register_push_device',
            params: anyNamed('params'),
            headers: anyNamed('headers'),
          ),
        ).called(1);

        timezone.timezone = 'Europe/Lisbon';
        await sut.register();
        expect(
          lastParams('register_push_device')['p_timezone'],
          'Europe/Lisbon',
        );

        push.token = 'token-2';
        await sut.register();
        expect(lastParams('register_push_device')['p_token'], 'token-2');
      },
    );

    test('does not mark as registered when the RPC fails', () async {
      when(
        api.rpc<Object?>(
          'register_push_device',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).thenThrow(Exception('network'));

      await expectLater(sut.register(), throwsException);

      reset(api);
      expect(await sut.register(), isTrue);
      verify(
        api.rpc<Object?>(
          'register_push_device',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).called(1);
    });
  });

  group('unregister', () {
    test(
      'removes the registered token server-side and deletes it locally',
      () async {
        await sut.register();

        await sut.unregister();

        expect(lastParams('unregister_push_device'), {'p_token': 'token-1'});
        expect(push.deleteTokenCalls, 1);
      },
    );

    test(
      'falls back to the SDK token when nothing was registered this run',
      () async {
        await sut.unregister();

        expect(lastParams('unregister_push_device'), {'p_token': 'token-1'});
        expect(push.deleteTokenCalls, 1);
      },
    );

    test('still deletes the local token when the RPC fails', () async {
      when(
        api.rpc<Object?>(
          'unregister_push_device',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).thenThrow(Exception('network'));

      await expectLater(sut.unregister(), throwsException);

      expect(push.deleteTokenCalls, 1);
    });

    test('blocks registering while the session is still active', () async {
      await sut.register();
      await sut.unregister();
      reset(api);

      expect(await sut.register(), isFalse);
      verifyNever(
        api.rpc<Object?>(
          'register_push_device',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      );
    });

    test('registers again after cancelSignOut when sign-out failed', () async {
      await sut.register();
      await sut.unregister();
      expect(await sut.register(), isFalse);

      sut.cancelSignOut(); // SignOut.signOut() threw; session is unchanged
      push.token = 'token-2';

      expect(await sut.register(), isTrue);
      expect(lastParams('register_push_device')['p_token'], 'token-2');
    });

    test(
      'cancelSignOut emits on watchTokenRefresh to trigger a re-sync',
      () async {
        final refreshes = <void>[];
        final sub = sut.watchTokenRefresh().listen(refreshes.add);
        await sut.register();
        await sut.unregister();

        sut.cancelSignOut();
        await Future<void>.delayed(Duration.zero);

        expect(refreshes, hasLength(1));
        await sub.cancel();
      },
    );

    test('does not register the token FCM mints right after deleteToken '
        'while signing out', () async {
      await sut.register();
      await sut.unregister(); // deleteToken() makes FCM mint a new token
      reset(api);

      // FCM emits onTokenRefresh; the coordinator calls register() while the
      // session still exists (SignOut ends it only after unregister).
      push.token = 'token-minted-by-fcm';
      push.refresh.add('token-minted-by-fcm');
      await Future<void>.delayed(Duration.zero);

      expect(await sut.register(), isFalse);
      verifyNever(
        api.rpc<Object?>(
          'register_push_device',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      );

      // The session ends and the user signs in again: now it registers.
      session.emit(null);
      await Future<void>.delayed(Duration.zero);
      session.emit(snapshot);
      await Future<void>.delayed(Duration.zero);

      expect(await sut.register(), isTrue);
      expect(
        lastParams('register_push_device')['p_token'],
        'token-minted-by-fcm',
      );
    });

    test('allows registering again once the session has ended', () async {
      await sut.register();
      await sut.unregister();
      session.emit(null);
      await Future<void>.delayed(Duration.zero);

      // Next login of the same user.
      session.emit(snapshot);
      await Future<void>.delayed(Duration.zero);
      push.token = 'token-2';

      expect(await sut.register(), isTrue);
      expect(lastParams('register_push_device')['p_token'], 'token-2');
    });

    test('allows registering when a different user signs in', () async {
      await sut.register();
      await sut.unregister();
      session.session = const AuthSessionSnapshot(
        accessToken: 'jwt-2',
        userId: 'user-2',
        isEmailConfirmed: true,
      );
      push.token = 'token-2';

      expect(await sut.register(), isTrue);
    });

    test('does not remember a registration that raced with sign-out', () async {
      final unblock = Completer<void>();
      when(
        api.rpc<Object?>(
          'register_push_device',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).thenAnswer((_) async {
        await unblock.future;
        return null;
      });

      final inFlight = sut.register();
      await Future<void>.delayed(Duration.zero);
      reset(api);
      await sut.unregister();
      unblock.complete();

      expect(await inFlight, isFalse);

      // After the session ends and the user returns, the same payload is sent.
      session.emit(null);
      await Future<void>.delayed(Duration.zero);
      session.emit(snapshot);
      await Future<void>.delayed(Duration.zero);
      push.token = 'token-1'; // the SDK issues a fresh token after logout
      expect(await sut.register(), isTrue);
      verify(
        api.rpc<Object?>(
          'register_push_device',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).called(1);
    });

    test('is a no-op on unsupported platforms', () async {
      push.isSupported = false;

      await sut.unregister();

      expect(push.deleteTokenCalls, 0);
    });
  });

  test('requestPermission maps the status to a bool', () async {
    expect(await sut.requestPermission(), isTrue);
    push.status = PushPermissionStatus.denied;
    expect(await sut.requestPermission(), isFalse);
  });

  test(
    'exposes token refresh and notification taps from the push service',
    () async {
      final refreshes = <void>[];
      final taps = <int?>[];
      sut.watchTokenRefresh().listen(refreshes.add);
      sut.watchNotificationTaps().listen(taps.add);

      push.refresh.add('token-9');
      push.taps.add(const PushMessage());
      await Future<void>.delayed(Duration.zero);

      expect(refreshes, hasLength(1));
      expect(taps, [null]);
    },
  );

  test('reads the push attempt from the data payload (1 to 3 only)', () async {
    final taps = <int?>[];
    final foreground = <int?>[];
    sut.watchNotificationTaps().listen(taps.add);
    sut.watchForegroundPushes().listen(foreground.add);

    for (final attempt in ['1', '3', '0', '4', 'x']) {
      push.taps.add(PushMessage(data: {'attempt': attempt}));
      push.foreground.add(PushMessage(data: {'attempt': attempt}));
    }
    push.foreground.add(const PushMessage(data: {'day': '2026-11-28'}));
    await Future<void>.delayed(Duration.zero);

    expect(taps, [1, 3, null, null, null]);
    expect(foreground, [1, 3, null, null, null, null]);
  });

  group('permission', () {
    test('maps the push service status', () async {
      push.status = PushPermissionStatus.granted;
      expect(await sut.permission(), NotificationPermission.granted);
      push.status = PushPermissionStatus.denied;
      expect(await sut.permission(), NotificationPermission.denied);
      push.status = PushPermissionStatus.notDetermined;
      expect(await sut.permission(), NotificationPermission.notDetermined);
    });

    test('is unsupported where push is unavailable', () async {
      push.isSupported = false;
      expect(await sut.permission(), NotificationPermission.unsupported);
    });
  });

  group('daily teaser preference', () {
    setUpAll(() {
      provideDummy<ApiResponse<Object?>>(
        const ApiResponse<Object?>(statusCode: 204, data: null),
      );
    });

    void stubRows(List<dynamic> rows) {
      when(
        api.get<List<dynamic>>(
          endpoint: 'push_devices',
          queryParameters: anyNamed('queryParameters'),
          headers: anyNamed('headers'),
        ),
      ).thenAnswer((_) async => rows);
    }

    test('reads notifications_enabled for this token', () async {
      stubRows([
        {'notifications_enabled': true},
      ]);

      expect(await sut.isTeaserEnabled(), isTrue);
      final query =
          verify(
                api.get<List<dynamic>>(
                  endpoint: 'push_devices',
                  queryParameters: captureAnyNamed('queryParameters'),
                  headers: anyNamed('headers'),
                ),
              ).captured.single
              as Map<String, Object?>;
      expect(query['token'], 'eq.token-1');
    });

    test('is off when disabled, unregistered or without a token', () async {
      stubRows([
        {'notifications_enabled': false},
      ]);
      expect(await sut.isTeaserEnabled(), isFalse);

      stubRows([]);
      expect(await sut.isTeaserEnabled(), isFalse);

      push.token = null;
      expect(await sut.isTeaserEnabled(), isFalse);
    });

    test('setTeaserEnabled PATCHes only notifications_enabled', () async {
      when(
        api.request<Object?>(
          method: anyNamed('method'),
          endpoint: anyNamed('endpoint'),
          queryParameters: anyNamed('queryParameters'),
          headers: anyNamed('headers'),
          body: anyNamed('body'),
        ),
      ).thenAnswer(
        (_) async => const ApiResponse<Object?>(statusCode: 204, data: null),
      );

      await sut.setTeaserEnabled(false);

      final captured = verify(
        api.request<Object?>(
          method: captureAnyNamed('method'),
          endpoint: captureAnyNamed('endpoint'),
          queryParameters: captureAnyNamed('queryParameters'),
          headers: anyNamed('headers'),
          body: captureAnyNamed('body'),
        ),
      ).captured;
      expect(captured[0], HttpMethod.patch);
      expect(captured[1], 'push_devices');
      expect(captured[2], {'token': 'eq.token-1'});
      expect(captured[3], {'notifications_enabled': false});
    });

    test('setTeaserEnabled does nothing without a token', () async {
      push.token = null;

      await sut.setTeaserEnabled(true);

      verifyNever(
        api.request<Object?>(
          method: anyNamed('method'),
          endpoint: anyNamed('endpoint'),
          queryParameters: anyNamed('queryParameters'),
          headers: anyNamed('headers'),
          body: anyNamed('body'),
        ),
      );
    });
  });

  test('openNotificationSettings opens the OS settings', () async {
    await sut.openNotificationSettings();

    expect(settings.openCalls, 1);
  });
}
