import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/analytics/merge_analytics.dart';
import 'package:lume/core/analytics/merge_analytics_events.dart';
import 'package:lume/core/analytics/merge_analytics_params.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/usecases/deliver_merge_order.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

import '../../helpers/fake_analytics.dart';
import '../../helpers/fake_merge_board_use_cases.dart';

MergePlayerState _player({int energy = 10, int coins = 0}) => MergePlayerState(
  boardSnapshot: const {},
  energy: energy,
  energyMax: 100,
  energyUpdatedAt: DateTime.utc(2026, 12, 12, 9),
  energyRegenSeconds: 120,
  coins: coins,
  museumStage: 1,
  orders: const [],
  discoveries: const [],
  serverTime: DateTime.utc(2026, 12, 12, 9),
);

const _catalog = MergeCatalog(
  items: [
    MergeCatalogItem(
      id: 'item-1',
      generator: 'easel',
      chain: 'renaissance',
      level: 1,
      name: 'Lápis',
      creatorOrPeriod: 'Renascimento',
      curiosity: 'Usado em esboços.',
    ),
    MergeCatalogItem(
      id: 'item-2',
      generator: 'easel',
      chain: 'renaissance',
      level: 2,
      name: 'Papel',
      creatorOrPeriod: 'Renascimento',
      curiosity: 'Base dos estudos.',
      trailId: 7,
    ),
  ],
  orders: [],
  museumStages: [],
);

class _GetState implements IGetMergeState {
  _GetState(this.results);

  /// Returned in order; an Exception is thrown instead of returned.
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
  Object? error;

  @override
  Future<MergeCatalog> call() async {
    if (error != null) throw error!;
    return _catalog;
  }
}

class _Watch implements IWatchMergeState {
  final updates = StreamController<MergePlayerState>.broadcast();

  @override
  Stream<MergePlayerState> call() => updates.stream;
}

class _NoDeliver implements IDeliverMergeOrder {
  @override
  Future<MergeEventResult> call({
    required String orderId,
    required List<MergeItemRef> items,
    required MergeBoard boardAfter,
  }) async => const MergeEventResult(saved: false);
}

void main() {
  late _GetState getState;
  late _GetCatalog getCatalog;
  late _Watch watch;
  late FakeAnalytics analytics;

  setUp(() {
    analytics = FakeAnalytics();
    getState = _GetState([_player()]);
    getCatalog = _GetCatalog();
    watch = _Watch();
    analytics = FakeAnalytics();
  });

  tearDown(() async => watch.updates.close());

  MergeBloc build() => MergeBloc(
    getState,
    getCatalog,
    watch,
    MergeAnalytics(analytics),
    FakeSpawnMergeItem([const MergeEventResult(saved: true)]),
    FakeMergeItems(),
    FakeSaveMergeBoard(),
    _NoDeliver(),
  );

  test('starts loading', () {
    expect(build().state.isLoading, isTrue);
  });

  blocTest<MergeBloc, MergeState>(
    'started loads the state and the catalog',
    build: build,
    act: (bloc) => bloc.add(const MergeStarted()),
    verify: (bloc) {
      expect(bloc.state.isReady, isTrue);
      expect(bloc.state.energy, 10);
      expect(bloc.state.catalog, same(_catalog));
    },
  );

  blocTest<MergeBloc, MergeState>(
    'a change on the player row updates the state without a new load',
    build: build,
    act: (bloc) async {
      bloc.add(const MergeStarted());
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      watch.updates.add(_player(energy: 42, coins: 7));
      await Future<void>.delayed(Duration.zero);
    },
    verify: (bloc) {
      expect(bloc.state.isReady, isTrue);
      expect(bloc.state.energy, 42);
      expect(bloc.state.coins, 7);
      expect(getState.calls, 1);
    },
  );

  blocTest<MergeBloc, MergeState>(
    'a failed refresh keeps the last state',
    build: build,
    act: (bloc) async {
      bloc.add(const MergeStarted());
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      watch.updates.addError(Exception('refresh failed'));
      await Future<void>.delayed(Duration.zero);
    },
    verify: (bloc) {
      expect(bloc.state.isReady, isTrue);
      expect(bloc.state.energy, 10);
    },
  );

  blocTest<MergeBloc, MergeState>(
    'a failed state load is an error',
    build: () {
      getState = _GetState([Exception('boom')]);
      return build();
    },
    act: (bloc) => bloc.add(const MergeStarted()),
    verify: (bloc) {
      expect(bloc.state.isError, isTrue);
      expect(bloc.state.player, isNull);
    },
  );

  blocTest<MergeBloc, MergeState>(
    'a failed catalog load is an error',
    build: () {
      getCatalog.error = Exception('boom');
      return build();
    },
    act: (bloc) => bloc.add(const MergeStarted()),
    verify: (bloc) => expect(bloc.state.isError, isTrue),
  );

  blocTest<MergeBloc, MergeState>(
    'a network failure is offline',
    build: () {
      getState = _GetState([const ApiNetworkException()]);
      return build();
    },
    act: (bloc) => bloc.add(const MergeStarted()),
    verify: (bloc) => expect(bloc.state.isOffline, isTrue),
  );

  blocTest<MergeBloc, MergeState>(
    'a timeout is offline',
    build: () {
      getCatalog.error = const ApiTimeoutException();
      return build();
    },
    act: (bloc) => bloc.add(const MergeStarted()),
    verify: (bloc) => expect(bloc.state.isOffline, isTrue),
  );

  blocTest<MergeBloc, MergeState>(
    'retry loads again after an error',
    build: () {
      getState = _GetState([const ApiNetworkException(), _player(energy: 5)]);
      return build();
    },
    act: (bloc) async {
      bloc.add(const MergeStarted());
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MergeRetried());
    },
    verify: (bloc) {
      expect(bloc.state.isReady, isTrue);
      expect(bloc.state.energy, 5);
      expect(getState.calls, 2);
    },
  );

  group('new discovery', () {
    Future<MergeBloc> started() async {
      final bloc = build()..add(const MergeStarted());
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      return bloc;
    }

    test('found items are queued once, in order', () async {
      final bloc = await started();
      bloc
        ..add(const MergeDiscoveriesFound(['item-1', 'item-2']))
        ..add(const MergeDiscoveriesFound(['item-2']));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.discoveryQueue, ['item-1', 'item-2']);
      expect(bloc.state.currentDiscovery?.itemId, 'item-1');
      await bloc.close();
    });

    test('a dismissed item is not queued again', () async {
      final bloc = await started();
      bloc.add(const MergeDiscoveriesFound(['item-1']));
      await Future<void>.delayed(Duration.zero);
      bloc
        ..add(const MergeDiscoveryDismissed())
        ..add(const MergeDiscoveriesFound(['item-1']));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.discoveryQueue, isEmpty);
      await bloc.close();
    });

    test('items missing from the catalog are skipped', () async {
      final bloc = await started();
      bloc.add(const MergeDiscoveriesFound(['unknown']));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.discoveryQueue, isEmpty);
      expect(bloc.state.currentDiscovery, isNull);
      await bloc.close();
    });

    test('nothing is queued before the catalog is loaded', () async {
      final bloc = build()..add(const MergeDiscoveriesFound(['item-1']));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.discoveryQueue, isEmpty);
      await bloc.close();
    });

    test('shown logs merge_discovery_opened for the current item', () async {
      final bloc = await started();
      bloc.add(const MergeDiscoveriesFound(['item-2']));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MergeDiscoveryShown());
      await Future<void>.delayed(Duration.zero);

      expect(analytics.events.map((e) => e.name), [
        MergeAnalyticsEvents.mergeOpened,
        MergeAnalyticsEvents.mergeDiscoveryOpened,
      ]);
      expect(analytics.events.last.parameters, {
        MergeAnalyticsParams.itemId: 'item-2',
      });
      await bloc.close();
    });

    test('shown with nothing queued logs nothing', () async {
      final bloc = await started();
      bloc.add(const MergeDiscoveryShown());
      await Future<void>.delayed(Duration.zero);

      expect(analytics.events.map((e) => e.name), [
        MergeAnalyticsEvents.mergeOpened,
      ]);
      await bloc.close();
    });

    test('dismissed moves on to the next discovery', () async {
      final bloc = await started();
      bloc.add(const MergeDiscoveriesFound(['item-1', 'item-2']));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MergeDiscoveryDismissed());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.currentDiscovery?.itemId, 'item-2');

      bloc.add(const MergeDiscoveryDismissed());
      bloc.add(const MergeDiscoveryDismissed());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.discoveryQueue, isEmpty);
      await bloc.close();
    });

    test('a player update keeps the queue', () async {
      final bloc = await started();
      bloc.add(const MergeDiscoveriesFound(['item-1']));
      await Future<void>.delayed(Duration.zero);
      watch.updates.add(_player(energy: 3));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.energy, 3);
      expect(bloc.state.discoveryQueue, ['item-1']);
      await bloc.close();
    });
  });

  blocTest<MergeBloc, MergeState>(
    'started logs merge_opened once and retry does not log it again',
    build: () {
      getState = _GetState([const ApiNetworkException(), _player()]);
      return build();
    },
    act: (bloc) async {
      bloc.add(const MergeStarted());
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MergeRetried());
    },
    verify: (bloc) {
      expect(analytics.events.map((e) => e.name), ['merge_opened']);
      expect(analytics.events.single.parameters, isNull);
    },
  );
}
