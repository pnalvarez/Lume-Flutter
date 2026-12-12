import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_delivery.dart';
import 'package:lume/layers/domain/models/merge/merge_event_id.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';

abstract interface class IDeliverMergeOrder {
  /// Delivers [items] for the order [orderId] (`order_delivered`). When the
  /// server accepts it, the board without those items, [boardAfter], is saved.
  ///
  /// Throws what the repository throws: a rejected delivery (the order is not
  /// active, or the items do not match) and a lost connection both surface as
  /// errors.
  Future<MergeEventResult> call({
    required String orderId,
    required List<MergeItemRef> items,
    required MergeBoard boardAfter,
  });
}

@Injectable(as: IDeliverMergeOrder)
class DeliverMergeOrder implements IDeliverMergeOrder {
  DeliverMergeOrder(this._repository);

  final IMergeRepository _repository;

  @override
  Future<MergeEventResult> call({
    required String orderId,
    required List<MergeItemRef> items,
    required MergeBoard boardAfter,
  }) async {
    final result = await _repository.emitEvent(
      type: MergeEventTypes.orderDelivered,
      payload: {
        'order_id': orderId,
        'items': [
          for (final item in items) {'chain': item.chain, 'level': item.level},
        ],
      },
      eventId: MergeEventIds.generate(),
    );
    if (!result.delivered) return result;

    try {
      await _repository.emitEvent(
        type: MergeEventTypes.boardSaved,
        payload: {'board': MergeDelivery.snapshotOf(boardAfter)},
        eventId: MergeEventIds.generate(),
      );
    } on Object {
      // The delivery already stands; the next board save carries the change.
    }
    return result;
  }
}
