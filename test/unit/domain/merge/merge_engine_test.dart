import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_engine.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';

MergeItem item(String chain, int level) =>
    MergeItem(chainId: chain, level: level);

MergeBoard boardWith(Map<int, MergeItem> items) {
  var board = MergeBoard.empty();
  items.forEach((index, value) => board = board.withItem(index, value));
  return board;
}

MergeBoard fullBoard() => MergeBoard.fromCells(
  List.generate(MergeBoard.cellCount, (_) => item('a', 1)),
);

void main() {
  group('spawn', () {
    test('puts a level-1 item of the chain in the first free cell', () {
      final next = MergeEngine.spawn(MergeBoard.empty(), chainId: 'a')!;

      expect(next.itemAt(0), item('a', 1));
      expect(next.itemCount, 1);
    });

    test('skips occupied cells', () {
      final board = boardWith({0: item('a', 3), 1: item('b', 2)});

      final next = MergeEngine.spawn(board, chainId: 'a')!;

      expect(next.itemAt(2), item('a', 1));
      expect(next.itemAt(0), item('a', 3));
      expect(next.itemCount, 3);
    });

    test('uses the last free cell on an almost full board', () {
      final board = fullBoard().withItem(MergeBoard.cellCount - 1, null);

      final next = MergeEngine.spawn(board, chainId: 'b')!;

      expect(next.itemAt(MergeBoard.cellCount - 1), item('b', 1));
      expect(next.isFull, isTrue);
    });

    test('is blocked when the board is full', () {
      expect(MergeEngine.spawn(fullBoard(), chainId: 'a'), isNull);
    });

    test('picks only free cells when given a random', () {
      final board = boardWith({for (var i = 0; i < 60; i++) i: item('a', 2)});
      final free = board.freeCells.toSet();

      for (var seed = 0; seed < 20; seed++) {
        final next = MergeEngine.spawn(
          board,
          chainId: 'a',
          random: Random(seed),
        )!;
        final spawned = next.freeCells.toSet();
        expect(free.difference(spawned).length, 1);
        expect(next.itemCount, 61);
      }
    });

    test('does not mutate the original board', () {
      final board = MergeBoard.empty();

      MergeEngine.spawn(board, chainId: 'a');

      expect(board.itemCount, 0);
    });
  });

  group('canMerge / merge', () {
    test('same chain and level merge into the next level at the target', () {
      final board = boardWith({3: item('a', 2), 10: item('a', 2)});

      final result = MergeEngine.merge(board, from: 3, to: 10)!;

      expect(result.created, item('a', 3));
      expect(result.cell, 10);
      expect(result.board.itemAt(10), item('a', 3));
      expect(result.board.itemAt(3), isNull);
      expect(result.board.itemCount, 1);
    });

    test('merging is symmetric in who is dragged', () {
      final board = boardWith({3: item('a', 2), 10: item('a', 2)});

      final result = MergeEngine.merge(board, from: 10, to: 3)!;

      expect(result.board.itemAt(3), item('a', 3));
      expect(result.board.itemAt(10), isNull);
    });

    test('different levels do not merge', () {
      final board = boardWith({0: item('a', 1), 1: item('a', 2)});

      expect(MergeEngine.canMerge(board, from: 0, to: 1), isFalse);
      expect(MergeEngine.merge(board, from: 0, to: 1), isNull);
    });

    test('different chains do not merge', () {
      final board = boardWith({0: item('a', 1), 1: item('b', 1)});

      expect(MergeEngine.canMerge(board, from: 0, to: 1), isFalse);
      expect(MergeEngine.merge(board, from: 0, to: 1), isNull);
    });

    test('an item cannot merge with itself', () {
      final board = boardWith({0: item('a', 1)});

      expect(MergeEngine.canMerge(board, from: 0, to: 0), isFalse);
      expect(MergeEngine.merge(board, from: 0, to: 0), isNull);
    });

    test('a free cell on either side does not merge', () {
      final board = boardWith({0: item('a', 1)});

      expect(MergeEngine.canMerge(board, from: 0, to: 1), isFalse);
      expect(MergeEngine.canMerge(board, from: 1, to: 0), isFalse);
      expect(MergeEngine.canMerge(board, from: 1, to: 2), isFalse);
    });

    test('the top level is unmergeable', () {
      final board = boardWith({
        0: item('a', MergeItem.maxLevel),
        1: item('a', MergeItem.maxLevel),
      });

      expect(MergeEngine.canMerge(board, from: 0, to: 1), isFalse);
      expect(MergeEngine.merge(board, from: 0, to: 1), isNull);
    });

    test('level 7 merges into the top level', () {
      final board = boardWith({0: item('a', 7), 1: item('a', 7)});

      final result = MergeEngine.merge(board, from: 0, to: 1)!;

      expect(result.created, item('a', MergeItem.maxLevel));
      expect(result.created.isMaxLevel, isTrue);
    });

    test('out of range cells do not merge', () {
      final board = boardWith({0: item('a', 1)});

      expect(MergeEngine.canMerge(board, from: -1, to: 0), isFalse);
      expect(
        MergeEngine.canMerge(board, from: 0, to: MergeBoard.cellCount),
        isFalse,
      );
      expect(MergeEngine.merge(board, from: 0, to: 99), isNull);
    });

    test('a merge frees a cell so spawn works again on a full board', () {
      final full = fullBoard();
      expect(MergeEngine.spawn(full, chainId: 'a'), isNull);

      final result = MergeEngine.merge(full, from: 0, to: 1)!;

      expect(result.board.isFull, isFalse);
      expect(MergeEngine.spawn(result.board, chainId: 'a')!.isFull, isTrue);
    });

    test('does not mutate the original board', () {
      final board = boardWith({0: item('a', 1), 1: item('a', 1)});

      MergeEngine.merge(board, from: 0, to: 1);

      expect(board.itemAt(0), item('a', 1));
      expect(board.itemAt(1), item('a', 1));
    });

    test('eight merges climb a chain from level 1 to the top', () {
      var board = MergeBoard.empty();
      for (var level = 1; level < MergeItem.maxLevel; level++) {
        board = board
            .withItem(0, item('a', level))
            .withItem(1, item('a', level));
        final result = MergeEngine.merge(board, from: 0, to: 1)!;
        expect(result.created.level, level + 1);
        board = result.board.withItem(1, null);
      }
    });
  });
}
