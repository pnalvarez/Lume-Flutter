import 'package:json_annotation/json_annotation.dart';

part 'merge_event_result_data.g.dart';

/// Payload of `merge_emit_event`. Unknown keys are ignored, so handlers from
/// later tickets can add fields without breaking older clients.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class MergeEventResultData {
  const MergeEventResultData({
    this.saved = false,
    this.newDiscoveryItemIds = const [],
    this.delivered = false,
    this.orderId,
    this.coinsAwarded = 0,
    this.coins,
    this.newOrderIds = const [],
    this.spawned = false,
    this.item,
    this.reason,
    this.energy,
  });

  @JsonKey(defaultValue: false)
  final bool saved;

  @JsonKey(defaultValue: <String>[])
  final List<String> newDiscoveryItemIds;

  @JsonKey(defaultValue: false)
  final bool delivered;

  final String? orderId;

  @JsonKey(defaultValue: 0)
  final int coinsAwarded;

  final int? coins;

  @JsonKey(defaultValue: <String>[])
  final List<String> newOrderIds;

  /// `spawn_requested`: whether an item was spawned.
  @JsonKey(defaultValue: false)
  final bool spawned;

  /// `spawn_requested`: the spawned item.
  final MergeSpawnedItemData? item;

  /// `spawn_requested`: why the spawn was rejected.
  final String? reason;

  /// Energy left after the event, when the handler reports it.
  final int? energy;

  factory MergeEventResultData.fromJson(Map<String, dynamic> json) =>
      _$MergeEventResultDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergeEventResultDataToJson(this);
}

/// The item a `spawn_requested` event returned.
@JsonSerializable(fieldRename: FieldRename.snake)
class MergeSpawnedItemData {
  const MergeSpawnedItemData({
    required this.itemId,
    required this.chain,
    required this.level,
  });

  final String itemId;
  final String chain;
  final int level;

  factory MergeSpawnedItemData.fromJson(Map<String, dynamic> json) =>
      _$MergeSpawnedItemDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergeSpawnedItemDataToJson(this);
}
