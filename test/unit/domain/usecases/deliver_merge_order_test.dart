import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';
import 'package:lume/layers/domain/usecases/deliver_merge_order.dart';

class _Emitted {
  _Emitted(this.type, this.payload, this.eventId);

  final String type;
  final Map<String, Object?> payload;
  final String eventId;
}

class _FakeRepository implements IMergeRepository {
  final emitted = <_Emitted>[];
  MergeEventResult deliveryResult = const MergeEventResult(
    saved: true,
    delivered: true,
    orderId: 'o1',
    coinsAwarded: 40,
  );
  Object? deliveryError;
  Object? saveError;

  @override
  Future<MergeEventResult> emitEvent({
    required String type,
    required Map<String, Object?> payload,
    required String eventId,
  }) async {
    emitted.add(_Emitted(type, payload, eventId));
    if (type == MergeEventTypes.orderDelivered) {
      if (deliveryError != null) throw deliveryError!;
      return deliveryResult;
    }
    if (saveError != null) throw saveError!;
    return const MergeEventResult(saved: true);
  }

  @override
  Future<MergeCatalog> getCatalog() => throw UnimplementedError();

  @override
  Future<MergePlayerState> getState() => throw UnimplementedError();

  @override
  Stream<MergePlayerState> watchState() => throw UnimplementedError();
}

const _items = [MergeItemRef(chain: 'europe', level: 2)];

void main() {
  late _FakeRepository repository;
  late DeliverMergeOrder deliver;
  final boardAfter = MergeBoard.empty().withItem(
    9,
    const MergeItem(chainId: 'americas', level: 1),
  );

  setUp(() {
    repository = _FakeRepository();
    deliver = DeliverMergeOrder(repository);
  });

  test('emits order_delivered with the items, then saves the board', () async {
    final result = await deliver(
      orderId: 'o1',
      items: _items,
      boardAfter: boardAfter,
    );

    expect(result.delivered, isTrue);
    expect(repository.emitted.map((e) => e.type), [
      MergeEventTypes.orderDelivered,
      MergeEventTypes.boardSaved,
    ]);
    expect(repository.emitted.first.payload, {
      'order_id': 'o1',
      'items': [
        {'chain': 'europe', 'level': 2},
      ],
    });
    final board = repository.emitted.last.payload['board']! as Map;
    expect((board['cells']! as List)[9], {'chain': 'americas', 'level': 1});
    expect(
      repository.emitted.first.eventId,
      isNot(repository.emitted.last.eventId),
    );
  });

  test('does not save the board when the delivery is not accepted', () async {
    repository.deliveryResult = const MergeEventResult(saved: false);

    final result = await deliver(
      orderId: 'o1',
      items: _items,
      boardAfter: boardAfter,
    );

    expect(result.delivered, isFalse);
    expect(repository.emitted, hasLength(1));
  });

  test('a rejected delivery surfaces the error and saves nothing', () async {
    repository.deliveryError = StateError('rejected');

    await expectLater(
      deliver(orderId: 'o1', items: _items, boardAfter: boardAfter),
      throwsStateError,
    );
    expect(repository.emitted, hasLength(1));
  });

  test('a failed board save does not undo the delivery', () async {
    repository.saveError = StateError('offline');

    final result = await deliver(
      orderId: 'o1',
      items: _items,
      boardAfter: boardAfter,
    );

    expect(result.delivered, isTrue);
    expect(result.coinsAwarded, 40);
  });
}
