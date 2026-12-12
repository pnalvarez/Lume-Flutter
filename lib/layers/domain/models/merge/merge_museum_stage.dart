/// One stage of the museum, bought with coins.
class MergeMuseumStage {
  const MergeMuseumStage({
    required this.stage,
    required this.name,
    required this.coinCost,
  }) : assert(stage >= 1, 'stage starts at 1'),
       assert(coinCost >= 0, 'coinCost must not be negative');

  /// Position of the stage, starting at 1.
  final int stage;
  final String name;

  /// Coins needed to reach this stage.
  final int coinCost;

  @override
  bool operator ==(Object other) =>
      other is MergeMuseumStage &&
      other.stage == stage &&
      other.name == name &&
      other.coinCost == coinCost;

  @override
  int get hashCode => Object.hash(stage, name, coinCost);
}
