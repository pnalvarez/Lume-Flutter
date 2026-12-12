import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Thin adapter over Supabase Realtime. The only type besides [IAuthService]
/// and bootstrap that may import the SDK.
abstract interface class IRealtimeClient {
  /// Emits each new row inserted into [table] where [filterColumn] equals
  /// [filterValue]. Cancelling the subscription leaves the channel.
  Stream<Map<String, dynamic>> watchInserts({
    required String table,
    required String filterColumn,
    required String filterValue,
    String schema = 'public',
  });

  /// Emits the new row of each insert or update on [table] where
  /// [filterColumn] equals [filterValue]. Deletes are ignored. Cancelling the
  /// subscription leaves the channel.
  ///
  /// [onSubscribed] runs each time the channel is joined, the first time and
  /// after a reconnect. Changes made before the join are not delivered, so
  /// callers re-read their data there.
  Stream<Map<String, dynamic>> watchRowChanges({
    required String table,
    required String filterColumn,
    required String filterValue,
    String schema = 'public',
    void Function()? onSubscribed,
  });
}

@LazySingleton(as: IRealtimeClient)
final class RealtimeClient implements IRealtimeClient {
  RealtimeClient() : this._();

  @visibleForTesting
  RealtimeClient.withClient(SupabaseClient client) : this._(client: client);

  RealtimeClient._({SupabaseClient? client}) : _clientOverride = client;

  final SupabaseClient? _clientOverride;

  SupabaseClient get _client => _clientOverride ?? Supabase.instance.client;

  @override
  Stream<Map<String, dynamic>> watchInserts({
    required String table,
    required String filterColumn,
    required String filterValue,
    String schema = 'public',
  }) {
    final controller = StreamController<Map<String, dynamic>>();
    RealtimeChannel? channel;

    controller.onListen = () {
      final topic =
          'inserts:$schema.$table:$filterColumn=$filterValue'
          ':${identityHashCode(controller)}';
      channel = _client
          .channel(topic)
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: schema,
            table: table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: filterColumn,
              value: filterValue,
            ),
            callback: (payload) {
              if (controller.isClosed) return;
              controller.add(Map<String, dynamic>.from(payload.newRecord));
            },
          )
          .subscribe();
    };

    controller.onCancel = () async {
      final subscribed = channel;
      channel = null;
      if (subscribed == null) return;
      await _client.removeChannel(subscribed);
    };

    return controller.stream;
  }

  @override
  Stream<Map<String, dynamic>> watchRowChanges({
    required String table,
    required String filterColumn,
    required String filterValue,
    String schema = 'public',
    void Function()? onSubscribed,
  }) {
    final controller = StreamController<Map<String, dynamic>>();
    RealtimeChannel? channel;

    void emit(PostgresChangePayload payload) {
      if (controller.isClosed) return;
      controller.add(Map<String, dynamic>.from(payload.newRecord));
    }

    controller.onListen = () {
      final topic =
          'changes:$schema.$table:$filterColumn=$filterValue'
          ':${identityHashCode(controller)}';
      final filter = PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: filterColumn,
        value: filterValue,
      );
      channel = _client
          .channel(topic)
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: schema,
            table: table,
            filter: filter,
            callback: emit,
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: schema,
            table: table,
            filter: filter,
            callback: emit,
          )
          .subscribe((status, _) {
            if (status != RealtimeSubscribeStatus.subscribed) return;
            if (controller.isClosed) return;
            onSubscribed?.call();
          });
    };

    controller.onCancel = () async {
      final subscribed = channel;
      channel = null;
      if (subscribed == null) return;
      await _client.removeChannel(subscribed);
    };

    return controller.stream;
  }
}
