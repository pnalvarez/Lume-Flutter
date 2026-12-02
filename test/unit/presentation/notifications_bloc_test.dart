import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/usecases/get_daily_teaser_status.dart';
import 'package:lume/layers/domain/usecases/open_notification_settings.dart';
import 'package:lume/layers/domain/usecases/set_daily_teaser_enabled.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_bloc.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_event.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_state.dart';
import '../../helpers/fake_curiosity_analytics.dart';
import '../../helpers/fake_remote_config.dart';

class _TeaserStatus implements IGetDailyTeaserStatus {
  DailyTeaserStatus result = DailyTeaserStatus.disabled;
  Object? error;
  var calls = 0;

  @override
  Future<DailyTeaserStatus> call() async {
    calls++;
    if (error != null) throw error!;
    return result;
  }
}

class _SetTeaser implements ISetDailyTeaserEnabled {
  DailyTeaserStatus result = DailyTeaserStatus.enabled;
  Object? error;
  final requested = <bool>[];

  /// When set, each call waits for its own completer so tests can resolve
  /// requests out of order.
  final pending = <Completer<DailyTeaserStatus>>[];
  var manual = false;

  @override
  Future<DailyTeaserStatus> call({required bool enabled}) async {
    requested.add(enabled);
    if (manual) {
      final completer = Completer<DailyTeaserStatus>();
      pending.add(completer);
      return completer.future;
    }
    if (error != null) throw error!;
    return result;
  }
}

class _OpenSettings implements IOpenNotificationSettings {
  var calls = 0;

  @override
  Future<void> call() async => calls++;
}

void main() {
  late _TeaserStatus teaserStatus;
  late _SetTeaser setTeaser;
  late _OpenSettings openSettings;
  late FakeCuriosityAnalytics curiosityAnalytics;
  late FakeRemoteConfig remoteConfig;

  setUp(() {
    teaserStatus = _TeaserStatus();
    setTeaser = _SetTeaser();
    openSettings = _OpenSettings();
    curiosityAnalytics = FakeCuriosityAnalytics();
    remoteConfig = FakeRemoteConfig();
  });

  NotificationsBloc buildBloc() => NotificationsBloc(
    teaserStatus,
    setTeaser,
    openSettings,
    curiosityAnalytics,
    remoteConfig,
  );

  NotificationsBloc seeded(DailyTeaserStatus status) {
    final bloc = buildBloc();
    bloc.emit(NotificationsState(teaser: status));
    return bloc;
  }

  group('daily curiosity flag off', () {
    test('hides the cell and skips the status lookup', () async {
      remoteConfig.dailyCuriosity = false;
      teaserStatus.result = DailyTeaserStatus.enabled;
      final bloc = buildBloc()..add(const NotificationsStarted());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.showCuriosityCell, isFalse);
      expect(teaserStatus.calls, 0);
      await bloc.close();
    });
  });

  group('loading', () {
    test('loads the toggle state on start', () async {
      teaserStatus.result = DailyTeaserStatus.enabled;
      final bloc = buildBloc()..add(const NotificationsStarted());
      await bloc.stream.firstWhere((s) => s.curiosityOn);

      expect(bloc.state.showCuriosityCell, isTrue);
      await bloc.close();
    });

    test('a failing status read keeps the cell hidden', () async {
      teaserStatus.error = StateError('offline');
      final bloc = buildBloc()..add(const NotificationsStarted());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.showCuriosityCell, isFalse);
      await bloc.close();
    });

    test('refresh re-reads the state', () async {
      final bloc = seeded(DailyTeaserStatus.blockedBySystem);
      teaserStatus.result = DailyTeaserStatus.enabled;

      bloc.add(const NotificationsRefreshed());
      await bloc.stream.firstWhere((s) => s.curiosityOn);

      expect(teaserStatus.calls, 1);
      await bloc.close();
    });
  });

  group('toggle', () {
    test('applies the result and logs the opt-in', () async {
      final bloc = seeded(DailyTeaserStatus.disabled);

      bloc.add(const NotificationsCuriosityToggled(enabled: true));
      await bloc.stream.firstWhere((s) => !s.isUpdating);

      expect(bloc.state.curiosityOn, isTrue);
      expect(setTeaser.requested, [true]);
      expect(bloc.state.isUpdating, isFalse);
      expect(curiosityAnalytics.calls, ['settingChanged:true']);
      await bloc.close();
    });

    test('logs the opt-out when turning it off', () async {
      final bloc = seeded(DailyTeaserStatus.enabled);
      setTeaser.result = DailyTeaserStatus.disabled;

      bloc.add(const NotificationsCuriosityToggled(enabled: false));
      await bloc.stream.firstWhere((s) => !s.isUpdating);

      expect(bloc.state.curiosityOn, isFalse);
      expect(curiosityAnalytics.calls, ['settingChanged:false']);
      await bloc.close();
    });

    test('OS denial leaves it blocked and logs nothing', () async {
      final bloc = seeded(DailyTeaserStatus.disabled);
      setTeaser.result = DailyTeaserStatus.blockedBySystem;

      bloc.add(const NotificationsCuriosityToggled(enabled: true));
      await bloc.stream.firstWhere((s) => s.blockedBySystem);

      expect(bloc.state.curiosityOn, isFalse);
      expect(bloc.state.canToggle, isFalse);
      expect(curiosityAnalytics.calls, isEmpty);
      await bloc.close();
    });

    test('is ignored while blocked by the system', () async {
      final bloc = seeded(DailyTeaserStatus.blockedBySystem);

      bloc.add(const NotificationsCuriosityToggled(enabled: true));
      await Future<void>.delayed(Duration.zero);

      expect(setTeaser.requested, isEmpty);
      await bloc.close();
    });

    test('flips the switch immediately, before the backend answers', () async {
      final bloc = seeded(DailyTeaserStatus.disabled);
      setTeaser.manual = true;

      bloc.add(const NotificationsCuriosityToggled(enabled: true));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.curiosityOn, isTrue);
      expect(bloc.state.canToggle, isTrue);
      expect(bloc.state.teaser, DailyTeaserStatus.disabled);

      setTeaser.pending.single.complete(DailyTeaserStatus.enabled);
      await bloc.stream.firstWhere((s) => !s.isUpdating);

      expect(bloc.state.curiosityOn, isTrue);
      await bloc.close();
    });

    test('rolls the switch back when the update fails', () async {
      final bloc = seeded(DailyTeaserStatus.disabled);
      setTeaser.manual = true;

      bloc.add(const NotificationsCuriosityToggled(enabled: true));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.curiosityOn, isTrue);

      setTeaser.pending.single.completeError(StateError('offline'));
      await bloc.stream.firstWhere((s) => s.errorMessage != null);

      expect(bloc.state.curiosityOn, isFalse);
      expect(bloc.state.isUpdating, isFalse);
      await bloc.close();
    });

    test('a stale response does not overwrite a newer press', () async {
      final bloc = seeded(DailyTeaserStatus.disabled);
      setTeaser.manual = true;

      bloc.add(const NotificationsCuriosityToggled(enabled: true));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const NotificationsCuriosityToggled(enabled: false));
      await Future<void>.delayed(Duration.zero);
      expect(setTeaser.requested, [true, false]);
      expect(bloc.state.curiosityOn, isFalse);

      // The older request answers last-but-one, then the newer one settles.
      setTeaser.pending[0].complete(DailyTeaserStatus.enabled);
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.curiosityOn, isFalse);
      expect(bloc.state.isUpdating, isTrue);

      setTeaser.pending[1].complete(DailyTeaserStatus.disabled);
      await bloc.stream.firstWhere((s) => !s.isUpdating);

      expect(bloc.state.curiosityOn, isFalse);
      expect(bloc.state.teaser, DailyTeaserStatus.disabled);
      expect(curiosityAnalytics.calls, ['settingChanged:false']);
      await bloc.close();
    });

    test('a failed update shows an error and re-reads the state', () async {
      final bloc = seeded(DailyTeaserStatus.disabled);
      setTeaser.error = StateError('offline');
      teaserStatus.result = DailyTeaserStatus.disabled;

      bloc.add(const NotificationsCuriosityToggled(enabled: true));
      await bloc.stream.firstWhere((s) => s.errorMessage != null);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.isUpdating, isFalse);
      expect(bloc.state.teaser, DailyTeaserStatus.disabled);
      expect(curiosityAnalytics.calls, isEmpty);
      await bloc.close();
    });
  });

  test('open settings delegates to the use case', () async {
    final bloc = seeded(DailyTeaserStatus.blockedBySystem);

    bloc.add(const NotificationsOpenSettingsPressed());
    await Future<void>.delayed(Duration.zero);

    expect(openSettings.calls, 1);
    await bloc.close();
  });
}
