import 'package:json_annotation/json_annotation.dart';

part 'merge_event_result_data.g.dart';

/// Payload of `merge_emit_event`. Unknown keys are ignored, so handlers from
/// later tickets can add fields without breaking older clients.
@JsonSerializable(fieldRename: FieldRename.snake)
class MergeEventResultData {
  const MergeEventResultData({
    this.saved = false,
    this.newDiscoveryItemIds = const [],
    this.delivered = false,
    this.orderId,
    this.coinsAwarded = 0,
    this.coins,
    this.newOrderIds = const [],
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

  factory MergeEventResultData.fromJson(Map<String, dynamic> json) =>
      _$MergeEventResultDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergeEventResultDataToJson(this);
}
