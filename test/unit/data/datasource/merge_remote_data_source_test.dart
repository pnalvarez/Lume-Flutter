import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/core/auth/auth_session.dart';
import 'package:lume/core/auth/auth_session_provider.dart';
import 'package:lume/core/errors/api_exception.dart';
import 'package:lume/core/realtime/realtime_client.dart';
import 'package:lume/core/storage/cache_keys.dart';
import 'package:lume/core/storage/in_memory_storage_client.dart';
import 'package:lume/layers/data/datasource/merge_remote_data_source.dart';
import 'package:mockito/mockito.dart';

import '../../../helpers/fake_auth_service.dart';
import '../../../helpers/mocks.mocks.dart';

class _WatchCall {
  _WatchCall({
    required this.table,
    required this.filterValue,
    required this.onSubscribed,
  }) {
    controller = StreamController<Map<String, dynamic>>.broadcast(
      onCancel: () {
        cancelled = true;
      },
    );
  }

  final String table;
  final String filterValue;
  final void Function()? onSubscribed;
  late final StreamController<Map<String, dynamic>> controller;
  var cancelled = false;
}

class _FakeRealtime implements IRealtimeClient {
  final calls = <_WatchCall>[];

  @override
  Stream<Map<String, dynamic>> watchInserts({
    required String table,
    required String filterColumn,
    required String filterValue,
    String schema = 'public',
  }) => throw UnimplementedError();

  @override
  Stream<Map<String, dynamic>> watchRowChanges({
    required String table,
    required String filterColumn,
    required String filterValue,
    String schema = 'public',
    void Function()? onSubscribed,
  }) {
    expect(filterColumn, 'user_id');
    final call = _WatchCall(
      table: table,
      filterValue: filterValue,
      onSubscribed: onSubscribed,
    );
    calls.add(call);
    return call.controller.stream;
  }
}

void main() {
  const user1 = AuthSessionSnapshot(
    accessToken: 'jwt',
    userId: 'user-1',
    email: 'ada@example.com',
    isEmailConfirmed: true,
  );
  const user2 = AuthSessionSnapshot(
    accessToken: 'jwt-2',
    userId: 'user-2',
    email: 'bob@example.com',
    isEmailConfirmed: true,
  );

  late MockIApiClient apiClient;
  late InMemoryStorageClient storage;
  late FakeAuthService auth;
  late AuthSessionProvider session;
  late _FakeRealtime realtime;
  late MergeRemoteDataSource sut;

  Map<String, dynamic> catalogJson() => {
    'items': [
      {
        'id': 'item-1',
        'generator': 'easel',
        'chain': 'renaissance',
        'level': 1,
        'name': 'Carvão de desenho',
        'creator_or_period': 'Renascimento',
        'curiosity': 'Fato.',
        'detail_image_ref': null,
        'trail_id': null,
        'submodule_id': 7,
      },
    ],
    'orders': [
      {
        'id': 'order-1',
        'slug': 'order-01',
        'character': 'Luminho',
        'order_text': 'Traga um esboço.',
        'required_items': [
          {'chain': 'renaissance', 'level': 2},
        ],
        'coin_reward': 10,
        'min_museum_stage': 1,
      },
    ],
    'museum_stages': [
      {
        'stage': 1,
        'name': 'Galeria',
        'coin_cost': 0,
        'unlocks': ['generator:easel'],
      },
    ],
  };

  Map<String, dynamic> stateJson({int energy = 40}) => {
    'board_snapshot': {'version': 1, 'cells': []},
    'energy': energy,
    'energy_max': 100,
    'energy_updated_at': '2026-12-12T09:00:00+00:00',
    'energy_regen_seconds': 300,
    'coins': 25,
    'museum_stage': 2,
    'unlocks': ['generator:easel', 'generator:globe'],
    'orders': [
      {
        'order_id': 'order-1',
        'status': 'active',
        'assigned_at': '2026-12-12T08:00:00+00:00',
        'delivered_at': null,
      },
    ],
    'discoveries': [
      {'item_id': 'item-1', 'discovered_at': '2026-12-12T08:30:00+00:00'},
    ],
    'server_time': '2026-12-12T09:10:00+00:00',
  };

  void stubCatalog(Map<String, dynamic> response) {
    when(
      apiClient.rpc<Map<String, dynamic>>(
        'merge_get_catalog',
        params: anyNamed('params'),
        headers: anyNamed('headers'),
      ),
    ).thenAnswer((_) async => response);
  }

  void stubCatalogError(Object error) {
    when(
      apiClient.rpc<Map<String, dynamic>>(
        'merge_get_catalog',
        params: anyNamed('params'),
        headers: anyNamed('headers'),
      ),
    ).thenThrow(error);
  }

  setUp(() {
    apiClient = MockIApiClient();
    storage = InMemoryStorageClient();
    auth = FakeAuthService(currentSession: user1);
    session = AuthSessionProvider(auth);
    realtime = _FakeRealtime();
    sut = MergeRemoteDataSource(apiClient, storage, realtime, session);
  });

  tearDown(() async {
    session.dispose();
    await auth.dispose();
    for (final call in realtime.calls) {
      if (!call.controller.isClosed) {
        await call.controller.close();
      }
    }
  });

  group('fetchCatalog', () {
    test('parses the catalog and caches it', () async {
      stubCatalog(catalogJson());

      final data = await sut.fetchCatalog();

      expect(data.items.single.creatorOrPeriod, 'Renascimento');
      expect(data.items.single.submoduleId, 7);
      expect(data.items.single.trailId, isNull);
      expect(data.orders.single.orderText, 'Traga um esboço.');
      expect(data.orders.single.requiredItems.single.level, 2);
      expect(data.museumStages.single.unlocks, ['generator:easel']);
      expect(await storage.containsKey(CacheKeys.mergeCatalog), isTrue);
    });

    test('serves the cached catalog when the RPC fails', () async {
      stubCatalog(catalogJson());
      await sut.fetchCatalog();
      stubCatalogError(const ApiHttpException(statusCode: 400));

      final data = await sut.fetchCatalog();

      expect(data.items.single.id, 'item-1');
    });

    test('rethrows the RPC error when nothing is cached', () async {
      stubCatalogError(const ApiHttpException(statusCode: 400));

      await expectLater(sut.fetchCatalog(), throwsA(isA<ApiHttpException>()));
    });

    test('treats a corrupt cache as a miss and rethrows', () async {
      await storage.write(CacheKeys.mergeCatalog, '{not json');
      stubCatalogError(const ApiHttpException(statusCode: 400));

      await expectLater(sut.fetchCatalog(), throwsA(isA<ApiHttpException>()));
    });

    test('tolerates missing lists', () async {
      stubCatalog(const <String, dynamic>{});

      final data = await sut.fetchCatalog();

      expect(data.items, isEmpty);
      expect(data.orders, isEmpty);
      expect(data.museumStages, isEmpty);
    });
  });

  group('fetchState', () {
    test('parses the player state and never caches it', () async {
      when(
        apiClient.rpc<Map<String, dynamic>>(
          'merge_get_state',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).thenAnswer((_) async => stateJson());

      final data = await sut.fetchState();

      expect(data.energy, 40);
      expect(data.energyMax, 100);
      expect(data.coins, 25);
      expect(data.museumStage, 2);
      expect(data.unlocks, ['generator:easel', 'generator:globe']);
      expect(data.boardSnapshot['version'], 1);
      expect(data.orders.single.orderId, 'order-1');
      expect(data.orders.single.deliveredAt, isNull);
      expect(data.discoveries.single.itemId, 'item-1');
      expect(data.serverTime, DateTime.utc(2026, 12, 12, 9, 10));
      expect(await storage.read(CacheKeys.mergeCatalog), isNull);
    });

    test('propagates a failed RPC', () async {
      when(
        apiClient.rpc<Map<String, dynamic>>(
          'merge_get_state',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).thenThrow(const ApiHttpException(statusCode: 400));

      await expectLater(sut.fetchState(), throwsA(isA<ApiHttpException>()));
    });
  });

  group('emitEvent', () {
    test('sends type, payload and event id and parses the result', () async {
      when(
        apiClient.rpc<Map<String, dynamic>>(
          'merge_emit_event',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).thenAnswer(
        (_) async => {
          'saved': true,
          'new_discovery_item_ids': ['item-1', 'item-2'],
        },
      );

      final result = await sut.emitEvent(
        type: 'board_saved',
        payload: {
          'board': {'version': 1, 'cells': []},
        },
        eventId: 'event-1',
      );

      expect(result.saved, isTrue);
      expect(result.newDiscoveryItemIds, ['item-1', 'item-2']);
      verify(
        apiClient.rpc<Map<String, dynamic>>(
          'merge_emit_event',
          params: {
            'p_type': 'board_saved',
            'p_payload': {
              'board': {'version': 1, 'cells': []},
            },
            'p_event_id': 'event-1',
          },
          headers: anyNamed('headers'),
        ),
      ).called(1);
    });

    test('retries a transient failure with the same event id', () async {
      var attempts = 0;
      when(
        apiClient.rpc<Map<String, dynamic>>(
          'merge_emit_event',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).thenAnswer((_) async {
        attempts++;
        if (attempts == 1) throw const ApiTimeoutException();
        return {'saved': true};
      });

      final result = await sut.emitEvent(
        type: 'board_saved',
        payload: const {},
        eventId: 'event-1',
      );

      expect(result.saved, isTrue);
      expect(result.newDiscoveryItemIds, isEmpty);
      final calls = verify(
        apiClient.rpc<Map<String, dynamic>>(
          'merge_emit_event',
          params: captureAnyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).captured;
      expect(calls, hasLength(2));
      expect((calls.first as Map)['p_event_id'], 'event-1');
      expect((calls.last as Map)['p_event_id'], 'event-1');
    });

    test('does not retry a rejected event', () async {
      when(
        apiClient.rpc<Map<String, dynamic>>(
          'merge_emit_event',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).thenThrow(const ApiHttpException(statusCode: 400));

      await expectLater(
        sut.emitEvent(type: 'bogus', payload: const {}, eventId: 'event-1'),
        throwsA(isA<ApiHttpException>()),
      );
      verify(
        apiClient.rpc<Map<String, dynamic>>(
          'merge_emit_event',
          params: anyNamed('params'),
          headers: anyNamed('headers'),
        ),
      ).called(1);
    });
  });

  group('watchPlayerChanges', () {
    test('ticks for each change of the signed-in player row', () async {
      var ticks = 0;
      final sub = sut.watchPlayerChanges().listen((_) => ticks++);
      await Future<void>.delayed(Duration.zero);

      expect(realtime.calls, hasLength(1));
      expect(realtime.calls.single.table, 'merge_players');
      expect(realtime.calls.single.filterValue, 'user-1');

      realtime.calls.single.controller.add({'user_id': 'user-1', 'coins': 5});
      realtime.calls.single.controller.add({'user_id': 'user-1', 'coins': 9});
      await Future<void>.delayed(Duration.zero);

      expect(ticks, 2);
      await sub.cancel();
    });

    test('sign-out cancels the subscription', () async {
      var ticks = 0;
      final sub = sut.watchPlayerChanges().listen((_) => ticks++);
      await Future<void>.delayed(Duration.zero);
      final first = realtime.calls.single;

      auth.currentSession = null;
      auth.controller.add(
        const AuthStateChange(kind: AuthChangeKind.signedOut),
      );
      await Future<void>.delayed(Duration.zero);

      expect(first.cancelled, isTrue);
      expect(realtime.calls, hasLength(1));
      expect(ticks, 0);
      await sub.cancel();
    });

    test('user switch watches the next user row', () async {
      var ticks = 0;
      final sub = sut.watchPlayerChanges().listen((_) => ticks++);
      await Future<void>.delayed(Duration.zero);

      auth.currentSession = user2;
      auth.controller.add(
        const AuthStateChange(kind: AuthChangeKind.signedIn, session: user2),
      );
      await Future<void>.delayed(Duration.zero);

      expect(realtime.calls, hasLength(2));
      expect(realtime.calls.first.cancelled, isTrue);
      expect(realtime.calls.last.filterValue, 'user-2');
      // The switch itself ticks, so the previous user's state is replaced.
      expect(ticks, 1);

      realtime.calls.last.controller.add({'user_id': 'user-2'});
      await Future<void>.delayed(Duration.zero);
      expect(ticks, 2);
      await sub.cancel();
    });

    test('two quick user switches end on the last user', () async {
      final sub = sut.watchPlayerChanges().listen((_) {});
      await Future<void>.delayed(Duration.zero);

      auth.currentSession = user2;
      auth.controller.add(
        const AuthStateChange(kind: AuthChangeKind.signedIn, session: user2),
      );
      auth.currentSession = user1;
      auth.controller.add(
        const AuthStateChange(kind: AuthChangeKind.signedIn, session: user1),
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(realtime.calls.last.filterValue, 'user-1');
      expect(realtime.calls.where((c) => !c.cancelled), hasLength(1));
      await sub.cancel();
    });

    test('a sign-out does not tick', () async {
      var ticks = 0;
      final sub = sut.watchPlayerChanges().listen((_) => ticks++);
      await Future<void>.delayed(Duration.zero);

      auth.currentSession = null;
      auth.controller.add(
        const AuthStateChange(kind: AuthChangeKind.signedOut),
      );
      await Future<void>.delayed(Duration.zero);

      expect(ticks, 0);
      await sub.cancel();
    });

    test('a token refresh for the same user keeps the channel', () async {
      final sub = sut.watchPlayerChanges().listen((_) {});
      await Future<void>.delayed(Duration.zero);

      const refreshed = AuthSessionSnapshot(
        accessToken: 'jwt-refreshed',
        userId: 'user-1',
        email: 'ada@example.com',
        isEmailConfirmed: true,
      );
      auth.currentSession = refreshed;
      auth.controller.add(
        const AuthStateChange(
          kind: AuthChangeKind.tokenRefreshed,
          session: refreshed,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(realtime.calls, hasLength(1));
      expect(realtime.calls.single.cancelled, isFalse);
      await sub.cancel();
    });

    test('ticks each time the channel is joined', () async {
      var ticks = 0;
      final sub = sut.watchPlayerChanges().listen((_) => ticks++);
      await Future<void>.delayed(Duration.zero);

      realtime.calls.single.onSubscribed!();
      realtime.calls.single.onSubscribed!();
      await Future<void>.delayed(Duration.zero);

      expect(ticks, 2);
      await sub.cancel();
    });

    test('cancelling the stream leaves the realtime channel', () async {
      final sub = sut.watchPlayerChanges().listen((_) {});
      await Future<void>.delayed(Duration.zero);

      await sub.cancel();

      expect(realtime.calls.single.cancelled, isTrue);
    });
  });
}
