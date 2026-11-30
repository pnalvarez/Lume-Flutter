import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/profile_strings.dart';
import 'package:lume/layers/domain/models/profile/profile_domain.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/usecases/get_daily_teaser_status.dart';
import 'package:lume/layers/domain/usecases/get_profile.dart';
import 'package:lume/layers/domain/usecases/open_notification_settings.dart';
import 'package:lume/layers/domain/usecases/set_daily_teaser_enabled.dart';
import 'package:lume/layers/domain/usecases/sign_out.dart';
import 'package:lume/layers/presentation/screens/profile/profile_bloc.dart';
import 'package:lume/layers/presentation/screens/profile/profile_event.dart';
import 'package:lume/layers/presentation/screens/profile/profile_state.dart';
import '../../helpers/fake_remote_config.dart';
import '../../helpers/fake_analytics.dart';
import '../../helpers/fake_curiosity_analytics.dart';

class _GetProfile implements IGetProfile {
  ProfileDomain result = const ProfileDomain(
    id: 'user-1',
    email: 'ada@example.com',
    fullName: 'Ada Lovelace',
    playerLevel: 5,
    totalXp: 1240,
    xpInLevel: 140,
    xpForNextLevel: 300,
    currentStreak: 7,
    bestStreak: 12,
    xpToday: 40,
    xpWeek: 210,
    daysInApp: 21,
    submodulesCompleted: 6,
  );
  Object? error;
  bool? lastForceRefresh;

  @override
  Future<ProfileDomain> call({bool forceRefresh = false}) async {
    lastForceRefresh = forceRefresh;
    if (error != null) throw error!;
    return result;
  }
}

class _SignOut implements ISignOut {
  var calls = 0;
  Object? error;

  @override
  Future<void> call() async {
    calls += 1;
    if (error != null) throw error!;
  }
}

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

  @override
  Future<DailyTeaserStatus> call({required bool enabled}) async {
    requested.add(enabled);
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
  late _GetProfile getProfile;
  late _SignOut signOut;
  late _TeaserStatus teaserStatus;
  late FakeCuriosityAnalytics curiosityAnalytics;
  late _SetTeaser setTeaser;
  late _OpenSettings openSettings;
  late FakeRemoteConfig remoteConfig;

  setUp(() {
    getProfile = _GetProfile();
    signOut = _SignOut();
    teaserStatus = _TeaserStatus();
    setTeaser = _SetTeaser();
    openSettings = _OpenSettings();
    curiosityAnalytics = FakeCuriosityAnalytics();
    remoteConfig = FakeRemoteConfig();
  });

  ProfileBloc buildBloc({FakeAnalytics? analytics}) => ProfileBloc(
    getProfile,
    signOut,
    analytics ?? FakeAnalytics(),
    teaserStatus,
    setTeaser,
    openSettings,
    curiosityAnalytics,
    remoteConfig,
  );

  group('daily curiosity flag off', () {
    test('hides the teaser cell and skips the status lookup', () async {
      remoteConfig.dailyCuriosity = false;
      teaserStatus.result = DailyTeaserStatus.enabled;
      final bloc = buildBloc();

      bloc.add(const ProfileStarted());
      await bloc.stream.firstWhere((s) => s.status == ProfileStatus.ready);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.showTeaserCard, isFalse);
      expect(teaserStatus.calls, 0);
      await bloc.close();
    });
  });

  group('daily teaser analytics', () {
    test('logs push_setting_changed after a successful toggle', () async {
      final bloc = buildBloc();
      bloc.emit(bloc.state.copyWith(teaser: DailyTeaserStatus.disabled));

      bloc.add(const ProfileTeaserToggled(enabled: true));
      await bloc.stream.firstWhere((s) => s.teaserOn);

      expect(curiosityAnalytics.calls, ['settingChanged:true']);
      await bloc.close();
    });

    test('logs the opt-out when turning the toggle off', () async {
      final bloc = buildBloc();
      bloc.emit(bloc.state.copyWith(teaser: DailyTeaserStatus.enabled));
      setTeaser.result = DailyTeaserStatus.disabled;

      bloc.add(const ProfileTeaserToggled(enabled: false));
      await bloc.stream.firstWhere((s) => !s.teaserOn);

      expect(curiosityAnalytics.calls, ['settingChanged:false']);
      await bloc.close();
    });

    test('logs nothing when the OS blocks turning it on', () async {
      final bloc = buildBloc();
      bloc.emit(bloc.state.copyWith(teaser: DailyTeaserStatus.disabled));
      setTeaser.result = DailyTeaserStatus.blockedBySystem;

      bloc.add(const ProfileTeaserToggled(enabled: true));
      await bloc.stream.firstWhere((s) => s.teaserBlockedBySystem);

      expect(curiosityAnalytics.calls, isEmpty);
      await bloc.close();
    });

    test('logs nothing when the update fails', () async {
      final bloc = buildBloc();
      bloc.emit(bloc.state.copyWith(teaser: DailyTeaserStatus.disabled));
      setTeaser.error = StateError('offline');

      bloc.add(const ProfileTeaserToggled(enabled: true));
      await bloc.stream.firstWhere((s) => s.errorMessage != null);

      expect(curiosityAnalytics.calls, isEmpty);
      await bloc.close();
    });
  });

  group('daily teaser', () {
    test('loads the toggle state with the profile', () async {
      teaserStatus.result = DailyTeaserStatus.enabled;
      final bloc = buildBloc()..add(const ProfileStarted());
      await bloc.stream.firstWhere(
        (s) => s.teaser == DailyTeaserStatus.enabled,
      );

      expect(bloc.state.status, ProfileStatus.ready);
      expect(bloc.state.showTeaserCard, isTrue);
      expect(bloc.state.teaserOn, isTrue);
      await bloc.close();
    });

    test(
      'a failing status read keeps the card hidden and profile ready',
      () async {
        teaserStatus.error = StateError('offline');
        final bloc = buildBloc()..add(const ProfileStarted());
        await bloc.stream.firstWhere((s) => s.status == ProfileStatus.ready);
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.showTeaserCard, isFalse);
        await bloc.close();
      },
    );

    test('keeps the teaser state across a profile refresh', () async {
      teaserStatus.result = DailyTeaserStatus.enabled;
      final bloc = buildBloc()..add(const ProfileStarted());
      await bloc.stream.firstWhere((s) => s.teaserOn);

      teaserStatus.error = StateError('offline');
      bloc.add(const ProfileStarted(forceRefresh: true));
      await bloc.stream.firstWhere((s) => s.status == ProfileStatus.ready);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.teaserOn, isTrue);
      await bloc.close();
    });

    test('toggling applies the result of the use case', () async {
      final bloc = buildBloc();
      bloc.emit(bloc.state.copyWith(teaser: DailyTeaserStatus.disabled));
      setTeaser.result = DailyTeaserStatus.enabled;

      bloc.add(const ProfileTeaserToggled(enabled: true));
      await bloc.stream.firstWhere((s) => s.teaserOn);

      expect(setTeaser.requested, [true]);
      expect(bloc.state.isUpdatingTeaser, isFalse);
      await bloc.close();
    });

    test(
      'OS denial while turning on leaves it blocked by the system',
      () async {
        final bloc = buildBloc();
        bloc.emit(bloc.state.copyWith(teaser: DailyTeaserStatus.disabled));
        setTeaser.result = DailyTeaserStatus.blockedBySystem;

        bloc.add(const ProfileTeaserToggled(enabled: true));
        await bloc.stream.firstWhere((s) => s.teaserBlockedBySystem);

        expect(bloc.state.teaserOn, isFalse);
        expect(bloc.state.canToggleTeaser, isFalse);
        await bloc.close();
      },
    );

    test('toggle is ignored while blocked by the system', () async {
      final bloc = buildBloc();
      bloc.emit(bloc.state.copyWith(teaser: DailyTeaserStatus.blockedBySystem));

      bloc.add(const ProfileTeaserToggled(enabled: true));
      await Future<void>.delayed(Duration.zero);

      expect(setTeaser.requested, isEmpty);
      await bloc.close();
    });

    test(
      'a failed update shows an error and re-reads the real state',
      () async {
        final bloc = buildBloc();
        bloc.emit(bloc.state.copyWith(teaser: DailyTeaserStatus.disabled));
        setTeaser.error = StateError('offline');
        teaserStatus.result = DailyTeaserStatus.disabled;

        bloc.add(const ProfileTeaserToggled(enabled: true));
        await bloc.stream.firstWhere((s) => s.errorMessage != null);
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.isUpdatingTeaser, isFalse);
        expect(bloc.state.teaser, DailyTeaserStatus.disabled);
        await bloc.close();
      },
    );

    test('open settings and refresh delegate to the use cases', () async {
      final bloc = buildBloc();
      bloc.emit(bloc.state.copyWith(teaser: DailyTeaserStatus.blockedBySystem));
      teaserStatus.result = DailyTeaserStatus.enabled;

      bloc.add(const ProfileTeaserSettingsPressed());
      bloc.add(const ProfileTeaserRefreshed());
      await bloc.stream.firstWhere((s) => s.teaserOn);

      expect(openSettings.calls, 1);
      await bloc.close();
    });
  });

  blocTest<ProfileBloc, ProfileState>(
    'loads profile stats into ready state',
    build: buildBloc,
    act: (bloc) => bloc.add(const ProfileStarted()),
    expect: () => [
      isA<ProfileState>().having(
        (s) => s.status,
        'status',
        ProfileStatus.loading,
      ),
      isA<ProfileState>()
          .having((s) => s.status, 'status', ProfileStatus.ready)
          .having((s) => s.displayName, 'displayName', 'Ada Lovelace')
          .having((s) => s.playerLevel, 'playerLevel', 5)
          .having((s) => s.currentStreak, 'currentStreak', 7)
          .having((s) => s.statTiles, 'statTiles', hasLength(6))
          .having((s) => s.statTiles[0].value, 'xp total', '1240')
          .having((s) => s.statTiles[2].value, 'xp today', '40')
          .having((s) => s.statTiles[3].value, 'xp week', '210')
          .having((s) => s.statTiles[5].value, 'level', '5'),
      // The teaser toggle state arrives right after, without delaying stats.
      isA<ProfileState>().having(
        (s) => s.teaser,
        'teaser',
        DailyTeaserStatus.disabled,
      ),
    ],
  );

  blocTest<ProfileBloc, ProfileState>(
    'emits error when load fails',
    build: () {
      getProfile.error = Exception('network');
      return buildBloc();
    },
    act: (bloc) => bloc.add(const ProfileStarted()),
    expect: () => [
      isA<ProfileState>().having(
        (s) => s.status,
        'status',
        ProfileStatus.loading,
      ),
      isA<ProfileState>()
          .having((s) => s.status, 'status', ProfileStatus.error)
          .having((s) => s.errorMessage, 'error', profileLoadError),
    ],
  );

  blocTest<ProfileBloc, ProfileState>(
    'forwards forceRefresh on retry',
    build: buildBloc,
    act: (bloc) => bloc.add(const ProfileStarted(forceRefresh: true)),
    verify: (_) => expect(getProfile.lastForceRefresh, isTrue),
  );

  blocTest<ProfileBloc, ProfileState>(
    'personal info opens personal info form',
    build: buildBloc,
    act: (bloc) => bloc.add(const ProfilePersonalInfoPressed()),
    expect: () => [
      isA<ProfileState>().having(
        (s) => s.destination,
        'destination',
        ProfileDestination.personalInfo,
      ),
    ],
  );

  blocTest<ProfileBloc, ProfileState>(
    'sign out goes to login',
    build: buildBloc,
    act: (bloc) => bloc.add(const ProfileSignOutPressed()),
    expect: () => [
      isA<ProfileState>().having((s) => s.isSigningOut, 'signingOut', isTrue),
      isA<ProfileState>()
          .having((s) => s.isSigningOut, 'signingOut', isFalse)
          .having(
            (s) => s.destination,
            'destination',
            ProfileDestination.login,
          ),
    ],
    verify: (_) => expect(signOut.calls, 1),
  );

  test('sign out clears analytics user id', () async {
    final analytics = FakeAnalytics();
    final bloc = buildBloc(analytics: analytics);
    bloc.add(const ProfileSignOutPressed());
    await bloc.stream.firstWhere(
      (s) => s.destination == ProfileDestination.login,
    );
    expect(analytics.userIds, [null]);
    await bloc.close();
  });

  blocTest<ProfileBloc, ProfileState>(
    'clears destination after navigation is handled',
    build: buildBloc,
    seed: () =>
        const ProfileState(destination: ProfileDestination.personalInfo),
    act: (bloc) => bloc.add(const ProfileNavigationHandled()),
    expect: () => [
      isA<ProfileState>().having((s) => s.destination, 'destination', isNull),
    ],
  );
}
