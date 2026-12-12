import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/layers/data/datasource/merge_remote_data_source.dart';
import 'package:lume/layers/data/models/merge_catalog_data.dart';
import 'package:lume/layers/data/models/merge_event_result_data.dart';
import 'package:lume/layers/data/models/merge_player_state_data.dart';
import 'package:lume/layers/data/repository/merge_repository.dart';

class _FakeMergeDataSource implements IMergeRemoteDataSource {
  final changes = StreamController<void>.broadcast();

  var stateCalls = 0;
  var coins = 0;
  Completer<void>? stateGate;
  Object? stateError;

  var catalog = const MergeCatalogData();
  MergeEventResultData eventResult = const MergeEventResultData(saved: true);
  final emitted = <Map<String, Object?>>[];

  @override
  Future<MergeCatalogData> fetchCatalog() async => catalog;

  @override
  Future<MergePlayerStateData> fetchState() async {
    stateCalls++;
    final gate = stateGate;
    if (gate != null) await gate.future;
    final error = stateError;
    if (error != null) throw error;
    return MergePlayerStateData(
      energy: 50,
      energyMax: 100,
      energyUpdatedAt: DateTime.utc(2026, 12, 12, 9),
      serverTime: DateTime.utc(2026, 12, 12, 9, 10),
      coins: coins,
    );
  }

  /// When true, every listener gets the tick the real data source sends once
  /// the realtime channel is joined.
  var joinOnListen = true;

  @override
  Stream<void> watchPlayerChanges() {
    return Stream<void>.multi((controller) {
      final subscription = changes.stream.listen(controller.add);
      controller.onCancel = subscription.cancel;
      if (joinOnListen) scheduleMicrotask(() => controller.add(null));
    });
  }

  @override
  Future<MergeEventResultData> emitEvent({
    required String type,
    required Map<String, Object?> payload,
    required String eventId,
  }) async {
    emitted.add({'type': type, 'payload': payload, 'eventId': eventId});
    return eventResult;
  }
}

void main() {
  late _FakeMergeDataSource dataSource;
  late MergeRepository sut;

  setUp(() {
    dataSource = _FakeMergeDataSource();
    sut = MergeRepository(dataSource);
  });

  tearDown(() async {
    MergeRepository.joinTimeout = const Duration(seconds: 5);
    await dataSource.changes.close();
  });

  test('getCatalog maps the data source catalog', () async {
    dataSource.catalog = const MergeCatalogData(
      museumStages: [
        MergeMuseumStageData(stage: 1, name: 'Galeria', coinCost: 0),
      ],
    );

    final catalog = await sut.getCatalog();

    expect(catalog.museumStages.single.name, 'Galeria');
  });

  test('getState maps the data source state', () async {
    dataSource.coins = 7;

    final state = await sut.getState();

    expect(state.coins, 7);
    expect(state.energy, 50);
    expect(state.energyMax, 100);
  });

  test('emitEvent forwards the event and maps the result', () async {
    dataSource.eventResult = const MergeEventResultData(
      saved: true,
      newDiscoveryItemIds: ['item-1'],
    );

    final result = await sut.emitEvent(
      type: 'board_saved',
      payload: const {'board': <String, Object?>{}},
      eventId: 'event-1',
    );

    expect(result.saved, isTrue);
    expect(result.newDiscoveryItemIds, ['item-1']);
    expect(dataSource.emitted.single['type'], 'board_saved');
    expect(dataSource.emitted.single['eventId'], 'event-1');
  });

  group('watchState', () {
    test('waits for the channel to join before the first read', () async {
      dataSource.joinOnListen = false;
      final states = <int>[];
      final sub = sut.watchState().listen((s) => states.add(s.coins));
      await Future<void>.delayed(Duration.zero);

      expect(dataSource.stateCalls, 0);

      dataSource.coins = 2;
      dataSource.changes.add(null); // the join tick
      await Future<void>.delayed(Duration.zero);

      expect(states, [2]);
      await sub.cancel();
    });

    test('reads anyway when the channel does not join in time', () async {
      MergeRepository.joinTimeout = const Duration(milliseconds: 40);
      dataSource.joinOnListen = false;
      final states = <int>[];
      final sub = sut.watchState().listen((s) => states.add(s.coins));

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(dataSource.stateCalls, 0);

      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(states, [0]);
      await sub.cancel();
    });

    test('a join before the timeout cancels the fallback read', () async {
      MergeRepository.joinTimeout = const Duration(milliseconds: 40);
      final sub = sut.watchState().listen((_) {});
      await Future<void>.delayed(Duration.zero);
      expect(dataSource.stateCalls, 1);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(dataSource.stateCalls, 1);
      await sub.cancel();
    });

    test('cancelling before the timeout never reads', () async {
      MergeRepository.joinTimeout = const Duration(milliseconds: 40);
      dataSource.joinOnListen = false;
      final sub = sut.watchState().listen((_) {});
      await sub.cancel();

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(dataSource.stateCalls, 0);
    });

    test('emits the current state first', () async {
      dataSource.coins = 1;
      final states = <int>[];
      final sub = sut.watchState().listen((s) => states.add(s.coins));
      await Future<void>.delayed(Duration.zero);

      expect(states, [1]);
      await sub.cancel();
    });

    test('re-reads the state after each player row change', () async {
      final states = <int>[];
      final sub = sut.watchState().listen((s) => states.add(s.coins));
      await Future<void>.delayed(Duration.zero);

      dataSource.coins = 10;
      dataSource.changes.add(null);
      await Future<void>.delayed(Duration.zero);
      dataSource.coins = 20;
      dataSource.changes.add(null);
      await Future<void>.delayed(Duration.zero);

      expect(states, [0, 10, 20]);
      await sub.cancel();
    });

    test('subscribes to changes before the first read finishes', () async {
      dataSource.stateGate = Completer<void>();
      final states = <int>[];
      final sub = sut.watchState().listen((s) => states.add(s.coins));
      await Future<void>.delayed(Duration.zero);

      // A change that lands while the first read is in flight is not lost.
      dataSource.coins = 5;
      dataSource.changes.add(null);
      await Future<void>.delayed(Duration.zero);
      dataSource.stateGate!.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(states.last, 5);
      expect(dataSource.stateCalls, 2);
      await sub.cancel();
    });

    test('coalesces a burst of changes into one extra read', () async {
      dataSource.stateGate = Completer<void>();
      final sub = sut.watchState().listen((_) {});
      await Future<void>.delayed(Duration.zero);

      dataSource.changes.add(null);
      dataSource.changes.add(null);
      dataSource.changes.add(null);
      // Let the three ticks arrive while the first read is still in flight.
      await Future<void>.delayed(Duration.zero);
      dataSource.stateGate!.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(dataSource.stateCalls, 2);
      await sub.cancel();
    });

    test('a failed refresh is an error event and the stream goes on', () async {
      final states = <int>[];
      final errors = <Object>[];
      final sub = sut.watchState().listen(
        (s) => states.add(s.coins),
        onError: errors.add,
      );
      await Future<void>.delayed(Duration.zero);

      dataSource.stateError = const ApiNetworkException();
      dataSource.changes.add(null);
      await Future<void>.delayed(Duration.zero);

      dataSource.stateError = null;
      dataSource.coins = 3;
      dataSource.changes.add(null);
      await Future<void>.delayed(Duration.zero);

      expect(errors.single, isA<ApiNetworkException>());
      expect(states, [0, 3]);
      await sub.cancel();
    });

    test('cancelling stops reading', () async {
      final sub = sut.watchState().listen((_) {});
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      dataSource.changes.add(null);
      await Future<void>.delayed(Duration.zero);

      expect(dataSource.stateCalls, 1);
      expect(dataSource.changes.hasListener, isFalse);
    });
  });
}
