import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_bloc.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_event.dart';
import 'package:lume/layers/presentation/screens/merge/album/merge_album_state.dart';

MergePlayerState _player({List<String> found = const []}) => MergePlayerState(
  boardSnapshot: const {},
  energy: 10,
  energyMax: 100,
  energyUpdatedAt: DateTime.utc(2026, 12, 13, 9),
  energyRegenSeconds: 120,
  coins: 0,
  museumStage: 1,
  orders: const [],
  discoveries: [
    for (final id in found)
      MergeDiscovery(itemId: id, discoveredAt: DateTime.utc(2026, 12, 13, 8)),
  ],
  serverTime: DateTime.utc(2026, 12, 13, 9),
);

const _catalog = MergeCatalog(
  items: [
    MergeCatalogItem(
      id: 'renaissance-1',
      generator: 'easel',
      chain: 'renaissance',
      level: 1,
      name: 'Lápis',
      creatorOrPeriod: 'Renascimento',
      curiosity: 'Curiosidade',
    ),
    MergeCatalogItem(
      id: 'renaissance-2',
      generator: 'easel',
      chain: 'renaissance',
      level: 2,
      name: 'Esboço',
      creatorOrPeriod: 'Renascimento',
      curiosity: 'Curiosidade',
    ),
  ],
  orders: [],
  museumStages: [],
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

void main() {
  late _GetState getState;
  late _Watch watch;

  setUp(() {
    getState = _GetState([
      _player(found: ['renaissance-1']),
    ]);
    watch = _Watch();
  });

  tearDown(() async => watch.updates.close());

  MergeAlbumBloc build() => MergeAlbumBloc(getState, _GetCatalog(), watch);

  Future<MergeAlbumBloc> started() async {
    final bloc = build();
    addTearDown(bloc.close);
    bloc.add(const MergeAlbumStarted());
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return bloc;
  }

  test('starts loading', () {
    expect(build().state.isLoading, isTrue);
  });

  blocTest<MergeAlbumBloc, MergeAlbumState>(
    'started loads the discoveries from the server state',
    build: build,
    act: (bloc) => bloc.add(const MergeAlbumStarted()),
    verify: (bloc) {
      expect(bloc.state.isReady, isTrue);
      expect(bloc.state.foundCount, 1);
      expect(bloc.state.catalog, same(_catalog));
    },
  );

  blocTest<MergeAlbumBloc, MergeAlbumState>(
    'a network failure on load is offline',
    build: () {
      getState = _GetState([const ApiNetworkException()]);
      return build();
    },
    act: (bloc) => bloc.add(const MergeAlbumStarted()),
    verify: (bloc) => expect(bloc.state.isOffline, isTrue),
  );

  blocTest<MergeAlbumBloc, MergeAlbumState>(
    'any other failure on load is an error',
    build: () {
      getState = _GetState([Exception('boom')]);
      return build();
    },
    act: (bloc) => bloc.add(const MergeAlbumStarted()),
    verify: (bloc) => expect(bloc.state.isError, isTrue),
  );

  blocTest<MergeAlbumBloc, MergeAlbumState>(
    'retried loads again after a failure',
    build: () {
      getState = _GetState([const ApiNetworkException(), _player()]);
      return build();
    },
    act: (bloc) async {
      bloc.add(const MergeAlbumStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const MergeAlbumRetried());
    },
    verify: (bloc) {
      expect(bloc.state.isReady, isTrue);
      expect(getState.calls, 2);
    },
  );

  test('a discovery made elsewhere shows up through the watcher', () async {
    final bloc = await started();
    expect(bloc.state.foundCount, 1);

    watch.updates.add(_player(found: ['renaissance-1', 'renaissance-2']));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.foundCount, 2);
  });

  test('tapping a found item opens its view and closing clears it', () async {
    final bloc = await started();

    bloc.add(const MergeAlbumItemOpened('renaissance-1'));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.openedItem?.name, 'Lápis');

    bloc.add(const MergeAlbumItemClosed());
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.openedItemId, isNull);
    expect(bloc.state.openedItem, isNull);
  });

  test('tapping an item not found yet opens nothing', () async {
    final bloc = await started();

    bloc.add(const MergeAlbumItemOpened('renaissance-2'));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.openedItemId, isNull);
  });

  test('closing with no view open emits nothing', () async {
    final bloc = await started();
    final states = <MergeAlbumState>[];
    final sub = bloc.stream.listen(states.add);

    bloc.add(const MergeAlbumItemClosed());
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    expect(states, isEmpty);
  });
}
