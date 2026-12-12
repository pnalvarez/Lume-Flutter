import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_delivery.dart';
import 'package:lume/layers/domain/models/merge/merge_event_id.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';

const _two = MergeItem(chainId: 'europe', level: 2);
const _one = MergeItem(chainId: 'europe', level: 1);

void main() {
  group('MergeDelivery.takeItems', () {
    test('removes one cell per required item, first match first', () {
      final board = MergeBoard.empty()
          .withItem(3, _two)
          .withItem(5, _two)
          .withItem(6, _one);

      final next = MergeDelivery.takeItems(board, const [
        MergeItemRef(chain: 'europe', level: 2),
      ]);

      expect(next, isNotNull);
      expect(next!.itemAt(3), isNull);
      expect(next.itemAt(5), _two);
      expect(next.itemAt(6), _one);
    });

    test('takes two copies of the same item', () {
      final board = MergeBoard.empty().withItem(1, _two).withItem(2, _two);

      final next = MergeDelivery.takeItems(board, const [
        MergeItemRef(chain: 'europe', level: 2),
        MergeItemRef(chain: 'europe', level: 2),
      ]);

      expect(next!.itemCount, 0);
    });

    test('returns null when an item is missing', () {
      final board = MergeBoard.empty().withItem(1, _two);

      final next = MergeDelivery.takeItems(board, const [
        MergeItemRef(chain: 'europe', level: 2),
        MergeItemRef(chain: 'europe', level: 2),
      ]);

      expect(next, isNull);
    });

    test('does not change the board it was given', () {
      final board = MergeBoard.empty().withItem(1, _two);

      MergeDelivery.takeItems(board, const [
        MergeItemRef(chain: 'europe', level: 2),
      ]);

      expect(board.itemAt(1), _two);
    });
  });

  group('MergeDelivery.snapshotOf', () {
    test('writes the server snapshot and reads back', () {
      final board = MergeBoard.empty().withItem(4, _two);

      final snapshot = MergeDelivery.snapshotOf(board);

      expect(snapshot['version'], 1);
      expect((snapshot['cells']! as List), hasLength(MergeBoard.cellCount));
      expect((snapshot['cells']! as List)[4], {'chain': 'europe', 'level': 2});
      expect((snapshot['cells']! as List)[0], isNull);
      expect(MergeBoard.fromSnapshot(snapshot), board);
    });
  });

  group('MergeEventIds', () {
    test('generates distinct version 4 UUIDs', () {
      final pattern = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      final first = MergeEventIds.generate();
      final second = MergeEventIds.generate();

      expect(first, matches(pattern));
      expect(second, matches(pattern));
      expect(first, isNot(second));
    });
  });
}
