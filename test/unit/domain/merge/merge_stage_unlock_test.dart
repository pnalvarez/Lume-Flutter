import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lume/layers/domain/helpers/merge_event_id.dart';
import 'package:lume/layers/domain/models/merge/merge_catalog.dart';
import 'package:lume/layers/domain/models/merge/merge_event_result.dart';
import 'package:lume/layers/domain/models/merge/merge_player_state.dart';
import 'package:lume/layers/domain/repository/merge_repository.dart';
import 'package:lume/layers/domain/usecases/request_merge_stage_unlock.dart';

class _FakeMergeRepository implements IMergeRepository {
  String? type;
  Map<String, Object?>? payload;
  String? eventId;

  @override
  Future<MergeEventResult> emitEvent({
    required String type,
    required Map<String, Object?> payload,
    required String eventId,
  }) async {
    this.type = type;
    this.payload = payload;
    this.eventId = eventId;
    return const MergeEventResult(saved: true);
  }

  @override
  Future<MergeCatalog> getCatalog() => throw UnimplementedError();

  @override
  Future<MergePlayerState> getState() => throw UnimplementedError();

  @override
  Stream<MergePlayerState> watchState() => throw UnimplementedError();
}

void main() {
  test('requesting a stage emits stage_unlock_requested', () async {
    final repository = _FakeMergeRepository();

    final result = await RequestMergeStageUnlock(repository)(
      stage: 3,
      eventId: 'event-1',
    );

    expect(result.saved, isTrue);
    expect(repository.type, 'stage_unlock_requested');
    expect(repository.payload, {'stage': 3});
    expect(repository.eventId, 'event-1');
  });

  test('newMergeEventId returns a version 4 UUID', () {
    final id = newMergeEventId(random: Random(1));

    expect(
      id,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-'
          r'[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
  });

  test('newMergeEventId differs between calls', () {
    expect(newMergeEventId(), isNot(newMergeEventId()));
  });
}
