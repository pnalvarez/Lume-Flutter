import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';
import 'package:lume/layers/domain/usecases/get_merge_catalog.dart';
import 'package:lume/layers/domain/usecases/get_merge_state.dart';
import 'package:lume/layers/domain/usecases/watch_merge_state.dart';

class _FakeMergeRepository implements IMergeRepository {
  _FakeMergeRepository(this.state);

  final MergePlayerState state;
  final catalog = const MergeCatalog(items: [], orders: [], museumStages: []);
  final updates = StreamController<MergePlayerState>.broadcast();
  var getStateCalls = 0;

  @override
  Future<MergePlayerState> getState() async {
    getStateCalls++;
    return state;
  }

  @override
  Stream<MergePlayerState> watchState() => updates.stream;

  @override
  Future<MergeCatalog> getCatalog() async => catalog;

  @override
  Future<MergeEventResult> emitEvent({
    required String type,
    required Map<String, Object?> payload,
    required String eventId,
  }) => throw UnimplementedError();
}

MergePlayerState _state({int coins = 0}) => MergePlayerState(
  boardSnapshot: const {},
  energy: 10,
  energyMax: 100,
  energyUpdatedAt: DateTime.utc(2026, 12, 12, 9),
  energyRegenSeconds: 300,
  coins: coins,
  museumStage: 1,
  orders: const [],
  discoveries: const [],
  serverTime: DateTime.utc(2026, 12, 12, 9, 5),
);

void main() {
  late _FakeMergeRepository repository;

  setUp(() => repository = _FakeMergeRepository(_state(coins: 4)));

  tearDown(() async => repository.updates.close());

  test('GetMergeState returns the repository state', () async {
    final result = await GetMergeState(repository).call();

    expect(result, same(repository.state));
    expect(repository.getStateCalls, 1);
  });

  test('GetMergeCatalog returns the repository catalog', () async {
    final result = await GetMergeCatalog(repository).call();

    expect(result, same(repository.catalog));
  });

  test('WatchMergeState forwards the repository stream', () async {
    final received = <int>[];
    final sub = WatchMergeState(
      repository,
    ).call().listen((s) => received.add(s.coins));

    repository.updates.add(_state(coins: 1));
    repository.updates.add(_state(coins: 2));
    await Future<void>.delayed(Duration.zero);

    expect(received, [1, 2]);
    await sub.cancel();
  });
}
