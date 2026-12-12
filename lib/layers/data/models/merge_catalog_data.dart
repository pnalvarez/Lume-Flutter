import 'package:json_annotation/json_annotation.dart';

part 'merge_catalog_data.g.dart';

/// Payload of `merge_get_catalog`.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class MergeCatalogData {
  const MergeCatalogData({
    this.items = const [],
    this.orders = const [],
    this.museumStages = const [],
  });

  @JsonKey(defaultValue: <MergeItemData>[])
  final List<MergeItemData> items;

  @JsonKey(defaultValue: <MergeOrderData>[])
  final List<MergeOrderData> orders;

  @JsonKey(defaultValue: <MergeMuseumStageData>[])
  final List<MergeMuseumStageData> museumStages;

  factory MergeCatalogData.fromJson(Map<String, dynamic> json) =>
      _$MergeCatalogDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergeCatalogDataToJson(this);
}

/// Row of `merge_items`.
@JsonSerializable(fieldRename: FieldRename.snake)
class MergeItemData {
  const MergeItemData({
    required this.id,
    required this.generator,
    required this.chain,
    required this.level,
    required this.name,
    required this.creatorOrPeriod,
    required this.curiosity,
    this.detailImageRef,
    this.trailId,
    this.submoduleId,
  });

  final String id;
  final String generator;
  final String chain;
  final int level;
  final String name;
  final String creatorOrPeriod;
  final String curiosity;
  final String? detailImageRef;
  final int? trailId;
  final int? submoduleId;

  factory MergeItemData.fromJson(Map<String, dynamic> json) =>
      _$MergeItemDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergeItemDataToJson(this);
}

/// Entry of `merge_orders.required_items`: `{"chain": text, "level": int}`.
@JsonSerializable()
class MergeItemRefData {
  const MergeItemRefData({required this.chain, required this.level});

  final String chain;
  final int level;

  factory MergeItemRefData.fromJson(Map<String, dynamic> json) =>
      _$MergeItemRefDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergeItemRefDataToJson(this);
}

/// Row of `merge_orders`.
@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class MergeOrderData {
  const MergeOrderData({
    required this.id,
    required this.slug,
    required this.character,
    required this.orderText,
    required this.requiredItems,
    required this.coinReward,
    this.minMuseumStage = 1,
  });

  final String id;
  final String slug;
  final String character;
  final String orderText;
  final List<MergeItemRefData> requiredItems;
  final int coinReward;

  @JsonKey(defaultValue: 1)
  final int minMuseumStage;

  factory MergeOrderData.fromJson(Map<String, dynamic> json) =>
      _$MergeOrderDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergeOrderDataToJson(this);
}

/// Row of `merge_museum_stages`.
@JsonSerializable(fieldRename: FieldRename.snake)
class MergeMuseumStageData {
  const MergeMuseumStageData({
    required this.stage,
    required this.name,
    required this.coinCost,
    this.unlocks = const [],
  });

  final int stage;
  final String name;
  final int coinCost;

  @JsonKey(defaultValue: <String>[])
  final List<String> unlocks;

  factory MergeMuseumStageData.fromJson(Map<String, dynamic> json) =>
      _$MergeMuseumStageDataFromJson(json);

  Map<String, dynamic> toJson() => _$MergeMuseumStageDataToJson(this);
}
