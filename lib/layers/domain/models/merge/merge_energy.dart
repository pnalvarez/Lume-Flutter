/// Energy the player spends to spawn items. Values are server-authoritative;
/// this model only mirrors them for the UI.
class MergeEnergy {
  const MergeEnergy({required this.current, required this.max})
    : assert(max >= 0, 'max must not be negative'),
      assert(current >= 0 && current <= max, 'current out of range');

  final int current;
  final int max;

  bool get isEmpty => current == 0;
  bool get isFull => current == max;

  /// Whether [cost] energy can be spent.
  bool canSpend(int cost) => cost >= 0 && current >= cost;

  /// A copy with [cost] energy spent. Throws when [canSpend] is false.
  MergeEnergy spend(int cost) {
    if (!canSpend(cost)) {
      throw ArgumentError.value(cost, 'cost', 'not enough energy');
    }
    return MergeEnergy(current: current - cost, max: max);
  }

  /// A copy with [amount] energy added, capped at [max].
  MergeEnergy grant(int amount) {
    if (amount < 0) {
      throw ArgumentError.value(amount, 'amount', 'must not be negative');
    }
    final next = current + amount;
    return MergeEnergy(current: next > max ? max : next, max: max);
  }

  @override
  bool operator ==(Object other) =>
      other is MergeEnergy && other.current == current && other.max == max;

  @override
  int get hashCode => Object.hash(current, max);
}
