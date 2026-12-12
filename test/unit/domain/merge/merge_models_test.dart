import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_energy.dart';
import 'package:lume/layers/domain/models/merge/merge_generator.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_museum_stage.dart';
import 'package:lume/layers/domain/models/merge/merge_order.dart';

void main() {
  group('MergeItem', () {
    test('next level and top level', () {
      const low = MergeItem(chainId: 'a', level: 1);
      const top = MergeItem(chainId: 'a', level: MergeItem.maxLevel);

      expect(low.next, const MergeItem(chainId: 'a', level: 2));
      expect(low.isMaxLevel, isFalse);
      expect(top.next, isNull);
      expect(top.isMaxLevel, isTrue);
    });

    test('equality and hash use chain and level', () {
      const a = MergeItem(chainId: 'a', level: 1);
      const same = MergeItem(chainId: 'a', level: 1);

      expect(a, same);
      expect(a.hashCode, same.hashCode);
      expect(a, isNot(const MergeItem(chainId: 'a', level: 2)));
      expect(a, isNot(const MergeItem(chainId: 'b', level: 1)));
      expect(a.toString(), contains('a'));
    });
  });

  group('MergeBoard', () {
    test('is 7 by 9', () {
      expect(MergeBoard.columns, 7);
      expect(MergeBoard.rows, 9);
      expect(MergeBoard.cellCount, 63);
      expect(MergeBoard.empty().cells.length, 63);
    });

    test('indexOf is row-major and validates bounds', () {
      expect(MergeBoard.indexOf(row: 0, column: 0), 0);
      expect(MergeBoard.indexOf(row: 0, column: 6), 6);
      expect(MergeBoard.indexOf(row: 1, column: 0), 7);
      expect(MergeBoard.indexOf(row: 8, column: 6), 62);
      expect(() => MergeBoard.indexOf(row: 9, column: 0), throwsRangeError);
      expect(() => MergeBoard.indexOf(row: 0, column: 7), throwsRangeError);
      expect(() => MergeBoard.indexOf(row: -1, column: 0), throwsRangeError);
    });

    test('fromCells rejects the wrong length', () {
      expect(() => MergeBoard.fromCells(const []), throwsArgumentError);
    });

    test('itemAt and withItem reject invalid indexes', () {
      final board = MergeBoard.empty();

      expect(() => board.itemAt(63), throwsRangeError);
      expect(() => board.itemAt(-1), throwsRangeError);
      expect(() => board.withItem(63, null), throwsRangeError);
    });

    test('cells are unmodifiable', () {
      expect(() => MergeBoard.empty().cells[0] = null, throwsUnsupportedError);
    });

    test('equality compares cells', () {
      const item = MergeItem(chainId: 'a', level: 1);

      expect(MergeBoard.empty(), MergeBoard.empty());
      expect(
        MergeBoard.empty().withItem(0, item),
        MergeBoard.empty().withItem(0, item),
      );
      expect(MergeBoard.empty().withItem(0, item), isNot(MergeBoard.empty()));
      expect(
        MergeBoard.empty().withItem(0, item).hashCode,
        MergeBoard.empty().withItem(0, item).hashCode,
      );
    });
  });

  group('MergeGenerator', () {
    test('spawns only its chains and compares by value', () {
      const easel = MergeGenerator(
        id: 'easel',
        name: 'Cavalete',
        chainIds: ['renaissance', 'impressionism'],
      );

      expect(easel.spawns('renaissance'), isTrue);
      expect(easel.spawns('europe'), isFalse);
      expect(
        easel,
        const MergeGenerator(
          id: 'easel',
          name: 'Cavalete',
          chainIds: ['renaissance', 'impressionism'],
        ),
      );
      expect(
        easel,
        isNot(
          const MergeGenerator(
            id: 'easel',
            name: 'Cavalete',
            chainIds: ['renaissance'],
          ),
        ),
      );
      expect(
        easel,
        isNot(
          const MergeGenerator(
            id: 'easel',
            name: 'Cavalete',
            chainIds: ['renaissance', 'europe'],
          ),
        ),
      );
      expect(
        easel.hashCode,
        const MergeGenerator(
          id: 'easel',
          name: 'Cavalete',
          chainIds: ['renaissance', 'impressionism'],
        ).hashCode,
      );
    });
  });

  group('MergeOrder', () {
    const a1 = MergeItem(chainId: 'a', level: 1);
    const a2 = MergeItem(chainId: 'a', level: 2);
    const order = MergeOrder(
      id: 'o1',
      character: 'Luminho',
      text: 'Preciso de duas peças',
      requiredItems: [a1, a1, a2],
      coinReward: 10,
    );

    test('defaults to the first museum stage', () {
      expect(order.minMuseumStage, 1);
    });

    test('is fulfilled only when every required slot is covered', () {
      expect(order.canBeFulfilledWith([a2, a1, a1]), isTrue);
      expect(order.canBeFulfilledWith([a1, a1, a2, a2]), isTrue);
      expect(order.canBeFulfilledWith([a1, a2]), isFalse);
      expect(order.canBeFulfilledWith(const []), isFalse);
    });

    test('compares by value', () {
      const same = MergeOrder(
        id: 'o1',
        character: 'Luminho',
        text: 'Preciso de duas peças',
        requiredItems: [a1, a1, a2],
        coinReward: 10,
      );
      const other = MergeOrder(
        id: 'o1',
        character: 'Luminho',
        text: 'Preciso de duas peças',
        requiredItems: [a1, a2],
        coinReward: 10,
      );

      expect(order, same);
      expect(order.hashCode, same.hashCode);
      expect(order, isNot(other));
    });
  });

  group('MergeEnergy', () {
    test('spend and grant stay within bounds', () {
      const energy = MergeEnergy(current: 3, max: 5);

      expect(energy.canSpend(3), isTrue);
      expect(energy.canSpend(4), isFalse);
      expect(energy.canSpend(-1), isFalse);
      expect(energy.spend(2), const MergeEnergy(current: 1, max: 5));
      expect(energy.grant(1), const MergeEnergy(current: 4, max: 5));
      expect(energy.grant(10), const MergeEnergy(current: 5, max: 5));
      expect(energy.isEmpty, isFalse);
      expect(energy.isFull, isFalse);
      expect(const MergeEnergy(current: 0, max: 5).isEmpty, isTrue);
      expect(const MergeEnergy(current: 5, max: 5).isFull, isTrue);
    });

    test('rejects invalid spends and grants', () {
      const energy = MergeEnergy(current: 1, max: 5);

      expect(() => energy.spend(2), throwsArgumentError);
      expect(() => energy.grant(-1), throwsArgumentError);
    });

    test('compares by value', () {
      expect(
        const MergeEnergy(current: 1, max: 5),
        const MergeEnergy(current: 1, max: 5),
      );
      expect(
        const MergeEnergy(current: 1, max: 5).hashCode,
        const MergeEnergy(current: 1, max: 5).hashCode,
      );
      expect(
        const MergeEnergy(current: 1, max: 5),
        isNot(const MergeEnergy(current: 2, max: 5)),
      );
    });
  });

  group('MergeMuseumStage', () {
    test('compares by value', () {
      const stage = MergeMuseumStage(stage: 1, name: 'Salão', coinCost: 0);

      expect(
        stage,
        const MergeMuseumStage(stage: 1, name: 'Salão', coinCost: 0),
      );
      expect(
        stage.hashCode,
        const MergeMuseumStage(stage: 1, name: 'Salão', coinCost: 0).hashCode,
      );
      expect(
        stage,
        isNot(const MergeMuseumStage(stage: 2, name: 'Salão', coinCost: 0)),
      );
    });
  });

  group('MergeBoard.fromSnapshot', () {
    Map<String, Object?> snapshot(List<Object?> cells) => {
      'version': 1,
      'cells': cells,
    };

    List<Object?> cells(Map<int, Object?> at) => [
      for (var i = 0; i < MergeBoard.cellCount; i++) at[i],
    ];

    test('reads the saved items into their cells', () {
      final board = MergeBoard.fromSnapshot(
        snapshot(
          cells({
            0: {'chain': 'renaissance', 'level': 2},
            62: {'chain': 'europe', 'level': 8},
          }),
        ),
      );

      expect(
        board.itemAt(0),
        const MergeItem(chainId: 'renaissance', level: 2),
      );
      expect(board.itemAt(62), const MergeItem(chainId: 'europe', level: 8));
      expect(board.itemCount, 2);
    });

    test('an empty snapshot gives an empty board', () {
      expect(MergeBoard.fromSnapshot(const {}), MergeBoard.empty());
    });

    test('a snapshot with the wrong number of cells gives an empty board', () {
      expect(
        MergeBoard.fromSnapshot(snapshot(const [null, null])),
        MergeBoard.empty(),
      );
    });

    test('skips cells that are not valid items', () {
      final board = MergeBoard.fromSnapshot(
        snapshot(
          cells({
            0: {'chain': 'europe', 'level': 0},
            1: {'chain': 'europe', 'level': 9},
            2: {'chain': '', 'level': 1},
            3: {'chain': 'europe', 'level': '1'},
            4: 'europe',
            5: {'chain': 'europe', 'level': 1},
          }),
        ),
      );

      expect(board.itemCount, 1);
      expect(board.itemAt(5), const MergeItem(chainId: 'europe', level: 1));
    });
  });
}
