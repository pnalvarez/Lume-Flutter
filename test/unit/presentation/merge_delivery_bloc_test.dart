import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/core/analytics/merge_analytics.dart';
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
import 'package:lume/layers/presentation/screens/merge/merge_delivery_state.dart';
import 'package:lume/layers/presentation/screens/merge/merge_event.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';

import '../../helpers/fake_analytics.dart';
import '../../helpers/fake_merge_board_use_cases.dart';

const _catalog = MergeCatalog(
  items: [
    MergeCatalogItem(
      id: 'europe-2',
      generator: 'globe',
      chain: 'europe',
      level: 2,
      name: 'Mapa antigo',
      creatorOrPeriod: 'Século XV',
      curiosity: 'Mapas antigos tinham monstros nos oceanos.',
    ),
  ],
  orders: [
    MergeCatalogOrder(
      id: 'o1',
      slug: 'o1',
      character: 'Marina',
      text: 'Preciso de um mapa.',
      requiredItems: [MergeItemRef(chain: 'europe', level: 2)],
      coinReward: 40,
      minMuseumStage: 1,
    ),
  ],
  museumStages: [],
);

Map<String, Object?> _snapshot(Map<int, (String, int)> items) => {
  'version': 1,
  'cells': [
    for (var i = 0; i < MergeBoard.cellCount; i++)
      items.containsKey(i)
          ? {'chain': items[i]!.$1, 'level': items[i]!.$2}
          : null,
  ],
};

MergePlayerState _player({
  Map<int, (String, int)> items = const {4: ('europe', 2), 5: ('americas', 1)},
  int coins = 0,
  List<String> orderIds = const ['o1'],
}) {
  final now = DateTime.utc(2026, 12, 12, 9);
  return MergePlayerState(
    boardSnapshot: _snapshot(items),
    energy: 10,
    energyMax: 100,
    energyUpdatedAt: now,
    energyRegenSeconds: 120,
    coins: coins,
    museumStage: 1,
    orders: [
      for (final id in orderIds)
        MergePlayerOrder(
          orderId: id,
          status: MergeOrderStatus.active,
          assignedAt: now,
        ),
    ],
    discoveries: const [],
    serverTime: now,
  );
}

class _GetState implements IGetMergeState {
  _GetState(this.results);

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

class _Deliver implements IDeliverMergeOrder {
  MergeEventResult result = const MergeEventResult(
    saved: true,
    delivered: true,
    orderId: 'o1',
    coinsAwarded: 40,
    coins: 40,
  );
  Object? error;
  Completer<void>? gate;
  final calls = <(String, List<MergeItemRef>, MergeBoard)>[];

  @override
  Future<MergeEventResult> call({
    required String orderId,
    required List<MergeItemRef> items,
    required MergeBoard boardAfter,
  }) async {
    calls.add((orderId, items, boardAfter));
    await gate?.future;
    if (error != null) throw error!;
    return result;
  }
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late _GetState getState;
  late _Watch watch;
  late _Deliver deliver;

  setUp(() {
    getState = _GetState([_player()]);
    watch = _Watch();
    deliver = _Deliver();
  });

  tearDown(() async => watch.updates.close());

  MergeBloc build() => MergeBloc(
    getState,
    _GetCatalog(),
    watch,
    MergeAnalytics(FakeAnalytics()),
    FakeSpawnMergeItem([const MergeEventResult(saved: true)]),
    FakeMergeItems(),
    FakeSaveMergeBoard(),
    deliver,
  );

  Future<void> start(MergeBloc bloc) async {
    bloc.add(const MergeStarted());
    await _settle();
  }

  blocTest<MergeBloc, MergeState>(
    'delivering a complete order shows the reaction, the coins and the next '
    'order from the server state',
    build: () {
      getState = _GetState([
        _player(),
        _player(items: const {5: ('americas', 1)}, coins: 40, orderIds: ['o2']),
      ]);
      return build();
    },
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
    },
    verify: (bloc) {
      expect(deliver.calls, hasLength(1));
      expect(deliver.calls.single.$1, 'o1');
      expect(deliver.calls.single.$3.itemAt(4), isNull);
      expect(deliver.calls.single.$3.itemAt(5), isNotNull);

      expect(bloc.state.delivery.isDelivered, isTrue);
      final reaction = bloc.state.delivery.reaction!;
      expect(reaction.character, 'Marina');
      expect(reaction.coinsAwarded, 40);
      expect(reaction.curiosity, contains('monstros'));
      expect(reaction.itemName, 'Mapa antigo');

      expect(bloc.state.coins, 40);
      expect(bloc.state.board.itemAt(4), isNull);
      expect(bloc.state.player!.orders.single.orderId, 'o2');
    },
  );

  blocTest<MergeBloc, MergeState>(
    'the delivery is busy while the server answers',
    build: () {
      deliver.gate = Completer<void>();
      return build();
    },
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
    },
    verify: (bloc) {
      expect(bloc.state.delivery.isBusy, isTrue);
      expect(bloc.state.canDeliver, isFalse);
      expect(bloc.state.delivery.notice, mergeDeliveryDelivering);
      deliver.gate!.complete();
    },
  );

  blocTest<MergeBloc, MergeState>(
    'a second request while one is running is ignored',
    build: () {
      deliver.gate = Completer<void>();
      return build();
    },
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
      deliver.gate!.complete();
      await _settle();
    },
    verify: (bloc) => expect(deliver.calls, hasLength(1)),
  );

  blocTest<MergeBloc, MergeState>(
    'an order the board cannot cover is not sent',
    build: () {
      getState = _GetState([
        _player(items: const {5: ('americas', 1)}),
      ]);
      return build();
    },
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
    },
    verify: (bloc) {
      expect(deliver.calls, isEmpty);
      expect(bloc.state.delivery.status, MergeDeliveryStatus.missingItems);
      expect(bloc.state.delivery.notice, mergeDeliveryMissingItems);
      expect(bloc.state.delivery.isProblem, isTrue);
    },
  );

  blocTest<MergeBloc, MergeState>(
    'an order that is not open is not sent',
    build: build,
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('unknown'));
      await _settle();
    },
    verify: (bloc) {
      expect(deliver.calls, isEmpty);
      expect(bloc.state.delivery.status, MergeDeliveryStatus.missingItems);
    },
  );

  blocTest<MergeBloc, MergeState>(
    'a refused delivery shows the rejection and reads the state again',
    build: () {
      deliver.error = const ApiHttpException(statusCode: 400);
      return build();
    },
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
    },
    verify: (bloc) {
      expect(bloc.state.delivery.status, MergeDeliveryStatus.rejected);
      expect(bloc.state.delivery.notice, mergeDeliveryRejected);
      expect(getState.calls, 2);
      expect(bloc.state.board.itemAt(4), isNotNull);
    },
  );

  blocTest<MergeBloc, MergeState>(
    'a server answer that is not a delivery is a rejection',
    build: () {
      deliver.result = const MergeEventResult(saved: false);
      return build();
    },
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
    },
    verify: (bloc) =>
        expect(bloc.state.delivery.status, MergeDeliveryStatus.rejected),
  );

  blocTest<MergeBloc, MergeState>(
    'a lost connection shows the failure and keeps the board',
    build: () {
      deliver.error = const ApiNetworkException();
      return build();
    },
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
    },
    verify: (bloc) {
      expect(bloc.state.delivery.status, MergeDeliveryStatus.failed);
      expect(bloc.state.delivery.notice, mergeDeliveryFailed);
      expect(getState.calls, 1);
      expect(bloc.state.board.itemAt(4), isNotNull);
    },
  );

  blocTest<MergeBloc, MergeState>(
    'a failed refresh after a delivery still shows the reaction',
    build: () {
      getState = _GetState([_player(), const ApiNetworkException()]);
      return build();
    },
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
    },
    verify: (bloc) => expect(bloc.state.delivery.isDelivered, isTrue),
  );

  blocTest<MergeBloc, MergeState>(
    'dismissing clears the delivery and allows the next one',
    build: build,
    act: (bloc) async {
      await start(bloc);
      bloc.add(const MergeOrderDeliveryRequested('o1'));
      await _settle();
      bloc.add(const MergeDeliveryDismissed());
      await _settle();
    },
    verify: (bloc) {
      expect(bloc.state.delivery.status, MergeDeliveryStatus.idle);
      expect(bloc.state.delivery.notice, isNull);
      expect(bloc.state.canDeliver, isTrue);
    },
  );

  test('a delivery before the first load does nothing', () async {
    final bloc = build();
    bloc.add(const MergeOrderDeliveryRequested('o1'));
    await _settle();

    expect(deliver.calls, isEmpty);
    expect(bloc.state.delivery.status, MergeDeliveryStatus.idle);
    await bloc.close();
  });

  group('MergeDeliveryReaction.from', () {
    test('has no curiosity when the catalog has none for the order', () {
      final reaction = MergeDeliveryReaction.from(
        order: _catalog.orders.single,
        catalog: const MergeCatalog(items: [], orders: [], museumStages: []),
        coinsAwarded: 10,
      );

      expect(reaction.curiosity, isNull);
      expect(reaction.itemName, isNull);
      expect(reaction.coinsAwarded, 10);
    });
  });
}
