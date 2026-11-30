import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/fake_curiosity_analytics.dart';
import 'package:lume/layers/domain/helpers/trail_progress_calculator.dart';
import 'package:lume/layers/domain/models/curiosity/curiosity_domain.dart';
import 'package:lume/layers/domain/models/game/game_trail_domain.dart';
import 'package:lume/layers/domain/models/profile/profile_domain.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/models/trail/trail_progress_domain.dart';
import 'package:lume/layers/domain/usecases/get_daily_curiosity.dart';
import 'package:lume/layers/domain/usecases/get_game_trails.dart';
import 'package:lume/layers/domain/usecases/get_profile.dart';
import 'package:lume/layers/domain/usecases/get_trail_progress.dart';
import 'package:lume/layers/domain/usecases/mark_curiosity_seen.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_bloc.dart';
import '../../helpers/fake_push_prompt.dart';
import '../../helpers/fake_remote_config.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_event.dart';
import 'package:lume/layers/presentation/screens/trail/home/home_state.dart';

class _Trails implements IGetGameTrails {
  @override
  Future<List<GameTrailDomain>> call({bool forceRefresh = false}) async => [];
}

class _Progress implements IGetTrailProgress {
  @override
  Future<TrailProgressDomain> call({bool forceRefresh = false}) async =>
      const TrailProgressDomain();
}

class _Profile implements IGetProfile {
  @override
  Future<ProfileDomain> call({bool forceRefresh = false}) async =>
      throw StateError('no profile');
}

class _Daily implements IGetDailyCuriosity {
  CuriosityDomain? result;
  Object? error;
  var calls = 0;

  @override
  Future<CuriosityDomain?> call({DateTime? now}) async {
    calls++;
    if (error != null) throw error!;
    return result;
  }
}

class _Mark implements IMarkCuriositySeen {
  final ids = <String>[];
  Object? error;

  @override
  Future<void> call(String curiosityId) async {
    ids.add(curiosityId);
    if (error != null) throw error!;
  }
}

CuriosityDomain _curiosity({String id = 'c1', bool opened = false}) =>
    CuriosityDomain(
      id: id,
      title: 'T',
      content: 'C',
      teaser: 'Te',
      opened: opened,
    );

void main() {
  late _Daily daily;
  late _Mark mark;
  late FakePushPrompt prompt;
  late FakeCuriosityAnalytics analytics;
  late FakeRemoteConfig remoteConfig;

  HomeBloc build() => HomeBloc(
    _Trails(),
    _Progress(),
    _Profile(),
    TrailProgressCalculator(),
    daily,
    mark,
    prompt.hasSeen,
    prompt.markSeen,
    prompt.getPermission,
    prompt.request,
    prompt.register,
    analytics,
    remoteConfig,
  );

  setUp(() {
    remoteConfig = FakeRemoteConfig();
    daily = _Daily();
    analytics = FakeCuriosityAnalytics();
    mark = _Mark();
    // Existing tests are about the curiosity dialog: skip the prompt.
    prompt = FakePushPrompt(seen: true);
  });

  test('first open of the day sets the pending flag once ready', () async {
    daily.result = _curiosity();
    final bloc = build()..add(const HomeStarted());
    await bloc.stream.firstWhere((s) => s.shouldShowCuriosityDialog);

    expect(bloc.state.status, HomeStatus.ready);
    expect(bloc.state.pendingCuriosityDialog, isTrue);
    expect(bloc.state.curiosity?.id, 'c1');
    await bloc.close();
  });

  group('daily curiosity flag off', () {
    setUp(() => remoteConfig.dailyCuriosity = false);

    test('hides the row, dialog and push prompt, and never fetches', () async {
      daily.result = _curiosity();
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.curiosity, isNull);
      expect(bloc.state.curiosityRow, isNull);
      expect(bloc.state.shouldShowCuriosityDialog, isFalse);
      expect(bloc.state.shouldShowPushPrompt, isFalse);
      expect(daily.calls, 0);
      expect(prompt.events, isEmpty);
      await bloc.close();
    });

    test('clears a curiosity loaded while the flag was on', () async {
      remoteConfig.dailyCuriosity = true;
      daily.result = _curiosity();
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.curiosity != null);

      remoteConfig.dailyCuriosity = false;
      bloc.add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.curiosity == null);

      expect(bloc.state.pendingCuriosityDialog, isFalse);
      expect(bloc.state.curiosityRow, isNull);
      await bloc.close();
    });
  });

  test('already opened (e.g. on another device) does not show', () async {
    daily.result = _curiosity(opened: true);
    final bloc = build()..add(const HomeStarted());
    await bloc.stream.firstWhere((s) => s.curiosity != null);

    expect(bloc.state.pendingCuriosityDialog, isFalse);
    expect(bloc.state.shouldShowCuriosityDialog, isFalse);
    await bloc.close();
  });

  test('no curiosity or load failure leaves Home untouched', () async {
    daily.result = null;
    var bloc = build()..add(const HomeStarted());
    await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.pendingCuriosityDialog, isFalse);
    await bloc.close();

    daily.error = StateError('boom');
    bloc = build()..add(const HomeStarted());
    await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.status, HomeStatus.ready);
    expect(bloc.state.pendingCuriosityDialog, isFalse);
    await bloc.close();
  });

  blocTest<HomeBloc, HomeState>(
    'handled marks seen, clears the flag and sets opened',
    build: build,
    seed: () => HomeState(
      status: HomeStatus.ready,
      curiosity: _curiosity(),
      pendingCuriosityDialog: true,
    ),
    act: (bloc) => bloc.add(const HomeCuriosityDialogHandled()),
    verify: (bloc) {
      expect(mark.ids, ['c1']);
      expect(bloc.state.pendingCuriosityDialog, isFalse);
      expect(bloc.state.curiosity?.opened, isTrue);
    },
  );

  blocTest<HomeBloc, HomeState>(
    'handled still clears the flag when marking fails',
    build: () {
      mark.error = StateError('offline');
      return build();
    },
    seed: () => HomeState(
      status: HomeStatus.ready,
      curiosity: _curiosity(),
      pendingCuriosityDialog: true,
    ),
    act: (bloc) => bloc.add(const HomeCuriosityDialogHandled()),
    verify: (bloc) {
      expect(bloc.state.pendingCuriosityDialog, isFalse);
      expect(bloc.state.curiosity?.opened, isTrue);
    },
  );

  blocTest<HomeBloc, HomeState>(
    'reopening an already seen curiosity does not mark it again',
    build: build,
    seed: () => HomeState(
      status: HomeStatus.ready,
      curiosity: _curiosity(opened: true),
    ),
    act: (bloc) => bloc
      ..add(const HomeCuriosityPressed())
      ..add(const HomeCuriosityDialogHandled()),
    verify: (bloc) {
      expect(mark.ids, isEmpty);
      expect(bloc.state.pendingCuriosityDialog, isFalse);
    },
  );

  blocTest<HomeBloc, HomeState>(
    'pressed is ignored without a curiosity or before ready',
    build: build,
    act: (bloc) => bloc.add(const HomeCuriosityPressed()),
    expect: () => <HomeState>[],
  );

  test('next day brings a new curiosity that shows again', () async {
    daily.result = _curiosity(id: 'day1');
    final bloc = build()..add(const HomeStarted());
    await bloc.stream.firstWhere((s) => s.shouldShowCuriosityDialog);
    bloc.add(const HomeCuriosityDialogHandled());
    await bloc.stream.firstWhere((s) => s.curiosity?.opened ?? false);

    // Same day refresh: repository reports it as opened, nothing shows.
    daily.result = _curiosity(id: 'day1', opened: true);
    bloc.add(const HomeStarted(forceRefresh: true));
    await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.pendingCuriosityDialog, isFalse);

    // Next day.
    daily.result = _curiosity(id: 'day2');
    bloc.add(const HomeStarted(forceRefresh: true));
    await bloc.stream.firstWhere((s) => s.shouldShowCuriosityDialog);
    expect(bloc.state.curiosity?.id, 'day2');
    await bloc.close();
  });

  group('push prompt', () {
    test('first open asks before the curiosity dialog (queue order)', () async {
      prompt = FakePushPrompt();
      daily.result = _curiosity();
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.curiosity != null);

      expect(bloc.state.shouldShowPushPrompt, isTrue);
      expect(bloc.state.pendingCuriosityDialog, isTrue);
      expect(bloc.state.shouldShowCuriosityDialog, isFalse);

      bloc.add(const HomePushPromptAnswered(allow: false));
      await bloc.stream.firstWhere((s) => s.shouldShowCuriosityDialog);

      expect(bloc.state.shouldShowPushPrompt, isFalse);
      await bloc.close();
    });

    test('is never shown again once answered', () async {
      prompt = FakePushPrompt();
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.pendingPushPrompt);

      bloc.add(const HomePushPromptAnswered(allow: false));
      await bloc.stream.firstWhere((s) => !s.pendingPushPrompt);
      expect(prompt.seen, isTrue);

      bloc.add(const HomeStarted(forceRefresh: true));
      await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.pendingPushPrompt, isFalse);
      await bloc.close();
    });

    test('does not show when already seen', () async {
      prompt = FakePushPrompt(seen: true);
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.pendingPushPrompt, isFalse);
      await bloc.close();
    });

    for (final permission in [
      NotificationPermission.granted,
      NotificationPermission.denied,
      NotificationPermission.unsupported,
    ]) {
      test('does not show when the OS permission is $permission', () async {
        prompt = FakePushPrompt(permission: permission);
        final bloc = build()..add(const HomeStarted());
        await bloc.stream.firstWhere((s) => s.status == HomeStatus.ready);
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.pendingPushPrompt, isFalse);
        await bloc.close();
      });
    }

    test('"Permitir" marks seen, asks the OS, then registers', () async {
      prompt = FakePushPrompt();
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.pendingPushPrompt);

      bloc.add(const HomePushPromptAnswered(allow: true));
      await bloc.stream.firstWhere((s) => !s.pendingPushPrompt);

      expect(prompt.events, ['mark', 'request', 'register']);
      await bloc.close();
    });

    test('"Agora não" marks seen and never asks the OS', () async {
      prompt = FakePushPrompt();
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.pendingPushPrompt);

      bloc.add(const HomePushPromptAnswered(allow: false));
      await bloc.stream.firstWhere((s) => !s.pendingPushPrompt);

      expect(prompt.events, ['mark']);
      await bloc.close();
    });

    test('a system denial does not register and is not re-asked', () async {
      prompt = FakePushPrompt(grantOnRequest: false);
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.pendingPushPrompt);

      bloc.add(const HomePushPromptAnswered(allow: true));
      await bloc.stream.firstWhere((s) => !s.pendingPushPrompt);

      expect(prompt.events, ['mark', 'request']);
      expect(prompt.seen, isTrue);
      await bloc.close();
    });

    test('an OS error still releases the queue', () async {
      prompt = FakePushPrompt()..requestError = StateError('boom');
      daily.result = _curiosity();
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.pendingPushPrompt);

      bloc.add(const HomePushPromptAnswered(allow: true));
      await bloc.stream.firstWhere((s) => s.shouldShowCuriosityDialog);

      expect(bloc.state.isHandlingPushPrompt, isFalse);
      await bloc.close();
    });

    test('while the answer is processed the dialog is not re-shown', () async {
      prompt = FakePushPrompt();
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.pendingPushPrompt);

      bloc.add(const HomePushPromptAnswered(allow: true));
      await bloc.stream.firstWhere((s) => s.isHandlingPushPrompt);

      expect(bloc.state.shouldShowPushPrompt, isFalse);
      await bloc.stream.firstWhere((s) => !s.pendingPushPrompt);
      await bloc.close();
    });
  });

  group('analytics', () {
    test('logs the prompt shown and each possible answer', () async {
      for (final (allow, grant, expected) in [
        (false, true, 'pushPromptResult:not_now'),
        (true, true, 'pushPromptResult:allowed'),
        (true, false, 'pushPromptResult:system_denied'),
      ]) {
        analytics = FakeCuriosityAnalytics();
        prompt = FakePushPrompt(grantOnRequest: grant);
        final bloc = build()..add(const HomeStarted());
        await bloc.stream.firstWhere((s) => s.pendingPushPrompt);

        bloc
          ..add(const HomePushPromptShown())
          ..add(HomePushPromptAnswered(allow: allow));
        await bloc.stream.firstWhere((s) => !s.pendingPushPrompt);

        expect(analytics.calls, ['pushPromptShown', expected]);
        await bloc.close();
      }
    });

    test('logs no result when the OS prompt throws', () async {
      prompt = FakePushPrompt()..requestError = StateError('boom');
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.pendingPushPrompt);

      bloc.add(const HomePushPromptAnswered(allow: true));
      await bloc.stream.firstWhere((s) => !s.pendingPushPrompt);

      expect(analytics.calls, isEmpty);
      await bloc.close();
    });

    test('logs shown/dismissed for the auto dialog as an app open', () async {
      daily.result = _curiosity();
      final bloc = build()..add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s.shouldShowCuriosityDialog);

      bloc
        ..add(const HomeCuriosityDialogShown())
        ..add(const HomeCuriosityDialogHandled());
      await bloc.stream.firstWhere((s) => !s.pendingCuriosityDialog);

      expect(analytics.calls, ['dialogShown:c1:card=false', 'dialogDismissed']);
      await bloc.close();
    });

    test(
      'card tap logs the tap and marks the next dialog as a card open',
      () async {
        daily.result = _curiosity();
        final bloc = build()..add(const HomeStarted());
        await bloc.stream.firstWhere((s) => s.shouldShowCuriosityDialog);
        bloc.add(const HomeCuriosityDialogHandled());
        await bloc.stream.firstWhere((s) => !s.pendingCuriosityDialog);
        analytics.calls.clear();

        bloc.add(const HomeCuriosityPressed());
        await bloc.stream.firstWhere((s) => s.pendingCuriosityDialog);
        bloc.add(const HomeCuriosityDialogShown());
        await Future<void>.delayed(Duration.zero);

        expect(analytics.calls, ['cardTapped:c1', 'dialogShown:c1:card=true']);
        await bloc.close();
      },
    );
  });
}
