import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_activity.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_event.dart';
import 'package:lume/layers/presentation/screens/merge/recharge/merge_recharge_state.dart';

import '../../helpers/fake_analytics.dart';

MergePlayerState _player({int energy = 0, List<String> granted = const []}) =>
    MergePlayerState(
      boardSnapshot: const {},
      energy: energy,
      energyMax: 100,
      energyUpdatedAt: DateTime.utc(2026, 12, 12, 9),
      energyRegenSeconds: 120,
      coins: 0,
      museumStage: 1,
      energyGrantedToday: granted,
      orders: const [],
      discoveries: const [],
      serverTime: DateTime.utc(2026, 12, 12, 9),
    );

class _GetState implements IGetMergeState {
  _GetState(this.result);

  final Object result;

  @override
  Future<MergePlayerState> call() async {
    final value = result;
    if (value is MergePlayerState) return value;
    throw value;
  }
}

class _Watch implements IWatchMergeState {
  final updates = StreamController<MergePlayerState>.broadcast();

  @override
  Stream<MergePlayerState> call() => updates.stream;
}

Future<void> _settle() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  late _Watch watch;
  late FakeAnalytics analytics;
  Object stateResult = _player();

  setUp(() {
    watch = _Watch();
    analytics = FakeAnalytics();
    stateResult = _player();
  });

  tearDown(() async => watch.updates.close());

  MergeRechargeBloc build() =>
      MergeRechargeBloc(_GetState(stateResult), watch, analytics);

  test('starts loading', () {
    expect(build().state.isLoading, isTrue);
  });

  blocTest<MergeRechargeBloc, MergeRechargeState>(
    'started loads the player state',
    build: build,
    act: (bloc) => bloc.add(const MergeRechargeStarted()),
    verify: (bloc) {
      expect(bloc.state.isReady, isTrue);
      expect(bloc.state.energy, 0);
    },
  );

  blocTest<MergeRechargeBloc, MergeRechargeState>(
    'a grant on the player row ticks the row without a new load',
    build: build,
    act: (bloc) async {
      bloc.add(const MergeRechargeStarted());
      await _settle();
      watch.updates.add(
        _player(energy: 2, granted: const ['learning:card_read']),
      );
      await _settle();
    },
    verify: (bloc) {
      expect(bloc.state.energy, 2);
      final done = [
        for (final row in bloc.state.rows)
          if (row.done) row.activity,
      ];
      expect(done, [MergeRechargeActivity.cardRead]);
    },
  );

  blocTest<MergeRechargeBloc, MergeRechargeState>(
    'a failed refresh keeps the last state',
    build: build,
    act: (bloc) async {
      bloc.add(const MergeRechargeStarted());
      await _settle();
      watch.updates.addError(Exception('refresh failed'));
      await _settle();
    },
    verify: (bloc) => expect(bloc.state.isReady, isTrue),
  );

  blocTest<MergeRechargeBloc, MergeRechargeState>(
    'a failed load is an error',
    build: () {
      stateResult = Exception('boom');
      return build();
    },
    act: (bloc) => bloc.add(const MergeRechargeStarted()),
    verify: (bloc) {
      expect(bloc.state.isError, isTrue);
      expect(bloc.state.player, isNull);
    },
  );

  blocTest<MergeRechargeBloc, MergeRechargeState>(
    'a network failure is offline',
    build: () {
      stateResult = const ApiNetworkException();
      return build();
    },
    act: (bloc) => bloc.add(const MergeRechargeStarted()),
    verify: (bloc) => expect(bloc.state.isOffline, isTrue),
  );

  blocTest<MergeRechargeBloc, MergeRechargeState>(
    'a trail activity logs merge_to_trail and asks to open the trail',
    build: build,
    act: (bloc) async {
      bloc.add(const MergeRechargeStarted());
      await _settle();
      bloc.add(
        const MergeRechargeActivityPressed(MergeRechargeActivity.cardRead),
      );
      await _settle();
    },
    verify: (bloc) {
      expect(bloc.state.openDestination, MergeRechargeDestination.trail);
      expect(analytics.hasEvent('merge_to_trail'), isTrue);
      expect(analytics.hasEvent('merge_to_game'), isFalse);
      expect(analytics.parametersFor('merge_to_trail'), {
        'activity': 'cardRead',
      });
    },
  );

  blocTest<MergeRechargeBloc, MergeRechargeState>(
    'a game activity logs merge_to_game and asks to open the games',
    build: build,
    act: (bloc) async {
      bloc.add(const MergeRechargeStarted());
      await _settle();
      bloc.add(
        const MergeRechargeActivityPressed(MergeRechargeActivity.minigame),
      );
      await _settle();
    },
    verify: (bloc) {
      expect(bloc.state.openDestination, MergeRechargeDestination.game);
      expect(analytics.hasEvent('merge_to_game'), isTrue);
    },
  );

  blocTest<MergeRechargeBloc, MergeRechargeState>(
    'handling the destination clears it',
    build: build,
    act: (bloc) async {
      bloc.add(const MergeRechargeStarted());
      await _settle();
      bloc.add(
        const MergeRechargeActivityPressed(MergeRechargeActivity.minigame),
      );
      await _settle();
      bloc.add(const MergeRechargeDestinationHandled());
      await _settle();
    },
    verify: (bloc) => expect(bloc.state.openDestination, isNull),
  );
}
