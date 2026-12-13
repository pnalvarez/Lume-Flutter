import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/models/merge/merge_board.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_id.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_item.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';
import 'package:lume/layers/domain/usecases/merge_items.dart';
import 'package:lume/layers/domain/usecases/save_merge_board.dart';
import 'package:lume/layers/domain/usecases/spawn_merge_item.dart';

class _FakeMergeRepository implements IMergeRepository {
  final events = <({String type, Map<String, Object?> payload, String id})>[];

  @override
  Future<MergeEventResult> emitEvent({
    required String type,
    required Map<String, Object?> payload,
    required String eventId,
  }) async {
    events.add((type: type, payload: payload, id: eventId));
    return const MergeEventResult(saved: true);
  }

  @override
  Future<MergeCatalog> getCatalog() => throw UnimplementedError();

  @override
  Future<MergePlayerState> getState() => throw UnimplementedError();

  @override
  Stream<MergePlayerState> watchState() => throw UnimplementedError();
}

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  late _FakeMergeRepository repository;

  setUp(() => repository = _FakeMergeRepository());

  group('SpawnMergeItem', () {
    test('emits spawn_requested with a new event id each time', () async {
      final sut = SpawnMergeItem(repository);

      await sut(generator: 'easel');
      await sut(generator: 'globe');

      expect(repository.events.map((e) => e.type), [
        MergeEventTypes.spawnRequested,
        MergeEventTypes.spawnRequested,
      ]);
      expect(repository.events.first.payload, {'generator': 'easel'});
      expect(repository.events.last.payload, {'generator': 'globe'});
      expect(repository.events.first.id, isNot(repository.events.last.id));
      expect(repository.events.first.id, matches(_uuid));
    });
  });

  group('SaveMergeBoard', () {
    test('emits board_saved with the board snapshot', () async {
      final board = MergeBoard.empty().withItem(
        3,
        const MergeItem(chainId: 'europe', level: 2),
      );

      await SaveMergeBoard(repository)(board);

      final event = repository.events.single;
      expect(event.type, MergeEventTypes.boardSaved);
      expect(event.payload, {'board': board.toSnapshot()});
      expect(event.id, matches(_uuid));
    });
  });

  group('MergeItems', () {
    const a1 = MergeItem(chainId: 'europe', level: 1);

    test('merges two equal items into the next level', () {
      final board = MergeBoard.empty().withItem(0, a1).withItem(1, a1);

      final result = const MergeItems()(board, from: 0, to: 1);

      expect(
        result!.board.itemAt(1),
        const MergeItem(chainId: 'europe', level: 2),
      );
      expect(result.board.itemAt(0), isNull);
    });

    test('returns null when the items do not match', () {
      final board = MergeBoard.empty()
          .withItem(0, a1)
          .withItem(1, const MergeItem(chainId: 'europe', level: 2));

      expect(const MergeItems()(board, from: 0, to: 1), isNull);
    });
  });

  group('MergeBoard.toSnapshot', () {
    test('reads back into the same board', () {
      final board = MergeBoard.empty()
          .withItem(0, const MergeItem(chainId: 'europe', level: 1))
          .withItem(62, const MergeItem(chainId: 'americas', level: 8));

      expect(MergeBoard.fromSnapshot(board.toSnapshot()), board);
    });

    test('an empty board has no items in its cells', () {
      final snapshot = MergeBoard.empty().toSnapshot();

      expect(snapshot['version'], 1);
      final cells = snapshot['cells']! as List;
      expect(cells.every((cell) => cell == null), isTrue);
    });
  });

  group('newMergeEventId', () {
    test('is a version 4 UUID', () {
      expect(newMergeEventId(), matches(_uuid));
    });

    test('is repeatable with the same random source', () {
      expect(newMergeEventId(Random(7)), newMergeEventId(Random(7)));
    });
  });
}
