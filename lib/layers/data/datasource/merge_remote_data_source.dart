import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:lume/core/auth/auth_session_provider.dart';
import 'package:lume/core/network/api_client.dart';
import 'package:lume/core/network/rpc_retry.dart';
import 'package:lume/core/realtime/realtime_client.dart';
import 'package:lume/core/storage/cache_keys.dart';
import 'package:lume/core/storage/storage_client.dart';
import 'package:lume/core/storage/storage_json.dart';
import 'package:lume/layers/data/json_map.dart';
import 'package:lume/layers/data/models/merge_catalog_data.dart';
import 'package:lume/layers/data/models/merge_event_result_data.dart';
import 'package:lume/layers/data/models/merge_player_state_data.dart';

abstract interface class IMergeRemoteDataSource {
  /// The catalog from `merge_get_catalog`. On a failed RPC, serves the cached
  /// copy; with no cache, rethrows.
  Future<MergeCatalogData> fetchCatalog();

  /// The signed-in player's state from `merge_get_state`. Never cached: Merge
  /// needs a connection and the server clock decides the energy.
  Future<MergePlayerStateData> fetchState();

  /// Emits one tick for every insert or update of the signed-in user's
  /// `merge_players` row, and one each time the realtime channel is joined
  /// (first join, reconnect), because changes made before the join are not
  /// delivered. Follows sign-in and sign-out; a token refresh for the same user
  /// keeps the channel. Switching to another user also ticks, so the state of
  /// the previous user is replaced right away.
  Stream<void> watchPlayerChanges();

  /// Calls `merge_emit_event`. Retrying is safe: [eventId] is its idempotency
  /// key, so a replay returns the first result.
  Future<MergeEventResultData> emitEvent({
    required String type,
    required Map<String, Object?> payload,
    required String eventId,
  });
}

@LazySingleton(as: IMergeRemoteDataSource)
final class MergeRemoteDataSource implements IMergeRemoteDataSource {
  MergeRemoteDataSource(
    this._apiClient,
    this._storage,
    this._realtime,
    this._session,
  );

  static const _playerTable = 'merge_players';
  static const _readAttempts = 3;

  final IApiClient _apiClient;
  final IStorageClient _storage;
  final IRealtimeClient _realtime;
  final IAuthSessionProvider _session;

  @override
  Future<MergeCatalogData> fetchCatalog() async {
    final Map<String, dynamic> raw;
    try {
      raw = await withRpcRetries(
        () => _apiClient.rpc<Map<String, dynamic>>('merge_get_catalog'),
        maxAttempts: _readAttempts,
      );
    } on Object {
      final cached = await _readCatalogCache();
      if (cached != null) return cached;
      rethrow;
    }

    final data = MergeCatalogData.fromJson(asJsonMap(raw));
    await _storage.writeObject(
      CacheKeys.mergeCatalog,
      data,
      (value) => value.toJson(),
    );
    return data;
  }

  @override
  Future<MergePlayerStateData> fetchState() async {
    final raw = await withRpcRetries(
      () => _apiClient.rpc<Map<String, dynamic>>('merge_get_state'),
      maxAttempts: _readAttempts,
    );
    return MergePlayerStateData.fromJson(asJsonMap(raw));
  }

  @override
  Stream<void> watchPlayerChanges() {
    return Stream<void>.multi((controller) {
      StreamSubscription<void>? authSub;
      StreamSubscription<Map<String, dynamic>>? rowSub;
      String? watchedUserId;
      var cancelled = false;
      // Session changes are handled one at a time, so a slow cancel of the old
      // channel never overlaps the subscription of the next one.
      var queue = Future<void>.value();

      Future<void> resubscribe({bool tick = true}) async {
        final userId = _session.userId;
        // Session changes also fire on token refresh; only a different user
        // needs a different channel.
        if (userId == watchedUserId) return;
        watchedUserId = userId;

        final previous = rowSub;
        rowSub = null;
        if (previous != null) await previous.cancel();
        if (cancelled || userId == null) return;

        rowSub = _realtime
            .watchRowChanges(
              table: _playerTable,
              filterColumn: 'user_id',
              filterValue: userId,
              onSubscribed: () => controller.add(null),
            )
            .listen((_) => controller.add(null), onError: controller.addError);
        // The first subscription is read by the caller anyway; after a
        // switch, or a sign-in later on, the state is stale or missing.
        if (tick) controller.add(null);
      }

      // Runs synchronously up to the first await, so the first subscription
      // is made before this returns.
      queue = resubscribe(tick: false);
      authSub = _session.changes.listen((_) {
        queue = queue
            .then((_) => resubscribe())
            .catchError(controller.addError);
      });
      controller.onCancel = () async {
        cancelled = true;
        await authSub?.cancel();
        await queue;
        await rowSub?.cancel();
      };
    });
  }

  @override
  Future<MergeEventResultData> emitEvent({
    required String type,
    required Map<String, Object?> payload,
    required String eventId,
  }) async {
    final raw = await withRpcRetries(
      () => _apiClient.rpc<Map<String, dynamic>>(
        'merge_emit_event',
        params: {'p_type': type, 'p_payload': payload, 'p_event_id': eventId},
      ),
      maxAttempts: _readAttempts,
    );
    return MergeEventResultData.fromJson(asJsonMap(raw));
  }

  Future<MergeCatalogData?> _readCatalogCache() async {
    try {
      return await _storage.readObject(
        CacheKeys.mergeCatalog,
        MergeCatalogData.fromJson,
      );
    } on Object {
      // Corrupt cache is treated as a miss.
      return null;
    }
  }
}
