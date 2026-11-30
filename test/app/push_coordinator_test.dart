import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/app/push_coordinator.dart';
import 'package:lume/layers/domain/usecases/register_push_device.dart';
import 'package:lume/layers/domain/usecases/watch_foreground_pushes.dart';
import 'package:lume/layers/domain/usecases/watch_push_notification_taps.dart';
import 'package:lume/layers/domain/usecases/watch_push_token_refresh.dart';

import '../helpers/fake_curiosity_analytics.dart';
import '../helpers/fake_push.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePushDeviceRepository repository;
  late StreamController<void> auth;
  late bool signedIn;
  late int homeOpened;
  late FakeCuriosityAnalytics analytics;
  late bool featureOn;

  PushCoordinator build() => PushCoordinator(
    registerPushDevice: RegisterPushDevice(repository),
    watchTokenRefresh: WatchPushTokenRefresh(repository),
    watchNotificationTaps: WatchPushNotificationTaps(repository),
    watchForegroundPushes: WatchForegroundPushes(repository),
    analytics: analytics,
    authSessionChanges: auth.stream,
    hasSession: () => signedIn,
    isFeatureEnabled: () => featureOn,
    onOpenHome: () => homeOpened++,
  );

  setUp(() {
    repository = FakePushDeviceRepository();
    auth = StreamController<void>.broadcast();
    signedIn = true;
    homeOpened = 0;
    analytics = FakeCuriosityAnalytics();
    featureOn = true;
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('registers on start when a session exists', () async {
    final sut = build()..start();
    await settle();

    expect(repository.registerCalls, 1);
    expect(repository.requestCalls, 0);
    await sut.dispose();
  });

  test(
    'does not register without a session, then registers on login',
    () async {
      signedIn = false;
      final sut = build()..start();
      await settle();
      expect(repository.registerCalls, 0);

      signedIn = true;
      auth.add(null);
      await settle();

      expect(repository.registerCalls, 1);
      await sut.dispose();
    },
  );

  group('daily curiosity flag off', () {
    setUp(() => featureOn = false);

    test('does not register the device', () async {
      final sut = build()..start();
      await settle();

      expect(repository.registerCalls, 0);
      await sut.dispose();
    });

    test('ignores taps and foreground pushes', () async {
      final sut = build()..start();
      await settle();

      repository.taps.add(1);
      repository.foreground.add(2);
      await settle();

      expect(homeOpened, 0);
      expect(analytics.calls, isEmpty);
      await sut.dispose();
    });

    test('resumes normal behaviour once the flag turns on', () async {
      final sut = build()..start();
      await settle();

      featureOn = true;
      auth.add(null);
      await settle();

      expect(repository.registerCalls, 1);
      await sut.dispose();
    });
  });

  test('never asks for permission itself (the Home dialog does)', () async {
    final sut = build()..start();
    await settle();

    expect(repository.events, ['register']);
    expect(repository.requestCalls, 0);
    await sut.dispose();
  });

  test('re-registers on token refresh and on app resume', () async {
    final sut = build()..start();
    await settle();

    repository.refresh.add(null);
    await settle();
    sut.didChangeAppLifecycleState(AppLifecycleState.paused);
    sut.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await settle();

    expect(repository.registerCalls, 3);
    await sut.dispose();
  });

  test('opens Home when a notification is tapped', () async {
    final sut = build()..start();

    repository.taps.add(1);
    await settle();

    expect(homeOpened, 1);
    await sut.dispose();
  });

  test(
    'reports push_opened with the attempt when a notification is tapped',
    () async {
      final sut = build()..start();

      repository.taps.add(2);
      await settle();

      expect(analytics.calls, ['pushOpened:2']);
      expect(homeOpened, 1);
      await sut.dispose();
    },
  );

  test(
    'reports push_received for foreground pushes, without opening Home',
    () async {
      final sut = build()..start();

      repository.foreground.add(3);
      repository.foreground.add(null);
      await settle();

      expect(analytics.calls, ['pushReceived:3', 'pushReceived:null']);
      expect(homeOpened, 0);
      await sut.dispose();
    },
  );

  test('overlapping triggers each run a sync in order', () async {
    final sut = build()..start();
    await settle();

    repository.refresh.add(null);
    repository.refresh.add(null);
    await settle();

    expect(repository.registerCalls, 3);
    await sut.dispose();
  });

  test('stops reacting after dispose', () async {
    final sut = build()..start();
    await settle();
    await sut.dispose();

    repository.taps.add(1);
    repository.refresh.add(null);
    await settle();

    expect(homeOpened, 0);
    expect(repository.registerCalls, 1);
  });
}
