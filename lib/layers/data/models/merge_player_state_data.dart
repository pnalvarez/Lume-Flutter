import 'package:json_annotation/json_annotation.dart';

part 'merge_player_state_data.g.dart';

/// Payload of `merge_get_state`.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class MergePlayerStateData {
  const MergePlayerStateData({
    required this.energy,
    required this.energyMax,
    required this.energyUpdatedAt,
    required this.serverTime,
    this.boardSnapshot = const {},
    this.energyRegenSeconds = 0,
    this.coins = 0,
    this.museumStage = 1,
    this.unlocks = const [],
    this.energyGrantedToday = const [],
    this.orders = const [],
    this.discoveries = const [],
  });

  @JsonKey(defaultValue: <String, dynamic>{})
  final Map<String, dynamic> boardSnapshot;

  final int energy;
  final int energyMax;
  final DateTime energyUpdatedAt;

  @JsonKey(defaultValue: 0)
  final int energyRegenSeconds;

  @JsonKey(defaultValue: 0)
  final int coins;

  @JsonKey(defaultValue: 1)
  final int museumStage;

  /// Keys unlocked by the museum stages reached so far, in stage order (for
  /// example `generator:globe`).
  @JsonKey(defaultValue: <String>[])
  final List<String> unlocks;

  /// Ledger reasons of today's energy grants (for example
  /// `learning:card_read`).
  @JsonKey(defaultValue: <String>[])
  final List<String> energyGrantedToday;

  @JsonKey(defaultValue: <MergePlayerOrderData>[])
  final List<MergePlayerOrderData> orders;

  @JsonKey(defaultValue: <MergeDiscoveryData>[])
  final List<MergeDiscoveryData> discoveries;

  final DateTime serverTime;

  factory MergePlayerStateData.fromJson(Map<String, dynamic> json) =>
      _$MergePlayerStateDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergePlayerStateDataToJson(this);
}

/// Entry of `merge_get_state.orders`.
@JsonSerializable(fieldRename: FieldRename.snake)
class MergePlayerOrderData {
  const MergePlayerOrderData({
    required this.orderId,
    required this.status,
    required this.assignedAt,
    this.deliveredAt,
  });

  final String orderId;
  final String status;
  final DateTime assignedAt;
  final DateTime? deliveredAt;

  factory MergePlayerOrderData.fromJson(Map<String, dynamic> json) =>
      _$MergePlayerOrderDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergePlayerOrderDataToJson(this);
}

/// Entry of `merge_get_state.discoveries`.
@JsonSerializable(fieldRename: FieldRename.snake)
class MergeDiscoveryData {
  const MergeDiscoveryData({required this.itemId, required this.discoveredAt});

  final String itemId;
  final DateTime discoveredAt;

  factory MergeDiscoveryData.fromJson(Map<String, dynamic> json) =>
      _$MergeDiscoveryDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergeDiscoveryDataToJson(this);
}
