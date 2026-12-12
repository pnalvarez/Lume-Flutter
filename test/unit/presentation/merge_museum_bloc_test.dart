import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/request_merge_stage_unlock.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_event.dart';
import 'package:lume/layers/presentation/screens/merge/museum/merge_museum_state.dart';

MergePlayerState _player({int stage = 1, int coins = 150}) =>
    MergePlayerState(
      boardSnapshot: const {},
      energy: 10,
      energyMax: 100,
      energyUpdatedAt: DateTime.utc(2026, 12, 12, 9),
      energyRegenSeconds: 120,
      coins: coins,
      museumStage: stage,
      orders: const [],
      discoveries: const [],
      serverTime: DateTime.utc(2026, 12, 12, 9),
    );

const _catalog = MergeCatalog(
  items: [],
  orders: [],
  museumStages: [
    MergeCatalogMuseumStage(
      stage: 1,
      name: 'Salão de Entrada',
      coinCost: 0,
      unlocks: ['generator:easel'],
    ),
    MergeCatalogMuseumStage(
      stage: 2,
      name: 'Galeria do Mundo',
      coinCost: 100,
      unlocks: ['generator:globe'],
    ),
  ],
);

class _GetState implements IGetMergeState {
  _GetState(this.results);

  /// Returned in order, repeating the last; an Exception is thrown instead.
  final List<Object> results;
  var calls = 0;

  @override
  Future<MergePlayerState> call() async {
    final next = results[calls < results.length ? calls : results.length - 1];
    calls++;
    if (next is MergePlayerState) return next;
    throw next;
  }
}

class _GetCatalog implements IGetMergeCatalog {
  @override
  Future<MergeCatalog> call() async => _catalog;
}

class _Watch implements IWatchMergeState {
  final updates = StreamController<MergePlayerState>.broadcast();

  @override
  Stream<MergePlayerState> call() => updates.stream;
}

class _RequestUnlock implements IRequestMergeStageUnlock {
  /// Answers in order, repeating the last; an Exception is thrown instead.
  final List<Object> answers = [const MergeEventResult(saved: true)];
  final stages = <int>[];
  final eventIds = <String>[];

  @override
  Future<MergeEventResult> call({
    required int stage,
    required String eventId,
  }) async {
    final index = stages.length < answers.length
        ? stages.length
        : answers.length - 1;
    stages.add(stage);
    eventIds.add(eventId);
    final answer = answers[index];
    if (answer is MergeEventResult) return answer;
    throw answer;
  }
}

void main() {
  late _GetState getState;
  late _Watch watch;
  late _RequestUnlock requestUnlock;

  setUp(() {
    getState = _GetState([_player()]);
    watch = _Watch();
    requestUnlock = _RequestUnlock();
  });

  tearDown(() async => watch.updates.close());

  MergeMuseumBloc build() =>
      MergeMuseumBloc(getState, _GetCatalog(), watch, requestUnlock);

  test('starts loading', () {
    expect(build().state.isLoading, isTrue);
  });

  blocTest<MergeMuseumBloc, MergeMuseumState>(
    'started loads the state and the catalog',
    build: build,
    act: (bloc) => bloc.add(const MergeMuseumStarted()),
    verify: (bloc) {
      expect(bloc.state.isReady, isTrue);
      expect(bloc.state.currentStage, 1);
      expect(bloc.state.catalog, same(_catalog));
    },
  );

  blocTest<MergeMuseumBloc, MergeMuseumState>(
    'a network failure on load is offline',
    build: () {
      getState = _GetState([const ApiNetworkException()]);
      return build();
    },
    act: (bloc) => bloc.add(const MergeMuseumStarted()),
    verify: (bloc) => expect(bloc.state.isOffline, isTrue),
  );

  blocTest<MergeMuseumBloc, MergeMuseumState>(
    'another failure on load is an error',
    build: () {
      getState = _GetState([Exception('boom')]);
      return build();
    },
    act: (bloc) => bloc.add(const MergeMuseumStarted()),
    verify: (bloc) => expect(bloc.state.isError, isTrue),
  );

  blocTest<MergeMuseumBloc, MergeMuseumState>(
    'a player update from the watcher is kept',
    build: build,
    act: (bloc) async {
      bloc.add(const MergeMuseumStarted());
      await Future<void>.delayed(Duration.zero);
      watch.updates.add(_player(coins: 999));
    },
    wait: const Duration(milliseconds: 20),
    verify: (bloc) => expect(bloc.state.coins, 999),
  );

  blocTest<MergeMuseumBloc, MergeMuseumState>(
    'unlock requests the next stage and shows the new stage',
    build: () {
      getState = _GetState([_player(), _player(stage: 2, coins: 50)]);
      return build();
    },
    act: (bloc) async {
      bloc.add(const MergeMuseumStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MergeMuseumUnlockRequested());
    },
    wait: const Duration(milliseconds: 20),
    verify: (bloc) {
      expect(requestUnlock.stages, [2]);
      expect(bloc.state.currentStage, 2);
      expect(bloc.state.coins, 50);
      expect(bloc.state.unlocking, isFalse);
      expect(bloc.state.unlockFailed, isFalse);
    },
  );

  blocTest<MergeMuseumBloc, MergeMuseumState>(
    'unlock does nothing when the coins are not enough',
    build: () {
      getState = _GetState([_player(coins: 10)]);
      return build();
    },
    act: (bloc) async {
      bloc.add(const MergeMuseumStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MergeMuseumUnlockRequested());
    },
    wait: const Duration(milliseconds: 20),
    verify: (bloc) => expect(requestUnlock.stages, isEmpty),
  );

  blocTest<MergeMuseumBloc, MergeMuseumState>(
    'a failed unlock is flagged and retried with the same event id',
    build: () {
      requestUnlock.answers
        ..clear()
        ..addAll([Exception('boom'), const MergeEventResult(saved: true)]);
      return build();
    },
    act: (bloc) async {
      bloc.add(const MergeMuseumStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MergeMuseumUnlockRequested());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state.unlockFailed, isTrue);
      expect(bloc.state.unlocking, isFalse);
      bloc.add(const MergeMuseumUnlockRequested());
    },
    wait: const Duration(milliseconds: 20),
    verify: (bloc) {
      expect(requestUnlock.eventIds, hasLength(2));
      expect(requestUnlock.eventIds[0], requestUnlock.eventIds[1]);
      expect(bloc.state.unlockFailed, isFalse);
    },
  );

  blocTest<MergeMuseumBloc, MergeMuseumState>(
    'an unsaved result counts as a failure',
    build: () {
      requestUnlock.answers
        ..clear()
        ..add(const MergeEventResult(saved: false));
      return build();
    },
    act: (bloc) async {
      bloc.add(const MergeMuseumStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MergeMuseumUnlockRequested());
    },
    wait: const Duration(milliseconds: 20),
    verify: (bloc) {
      expect(bloc.state.unlockFailed, isTrue);
      expect(bloc.state.status, MergeStatus.ready);
    },
  );
}
