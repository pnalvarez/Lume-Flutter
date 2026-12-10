/// One item on the Merge board: a [level] inside a [chainId].
///
/// Two items merge when they share the chain and level and the level is below
/// [maxLevel].
class MergeItem {
  const MergeItem({required this.chainId, required this.level})
    : assert(level >= minLevel && level <= maxLevel, 'level out of range');

  /// First level of every chain; what generators spawn.
  static const int minLevel = 1;

  /// Top level of every chain. It cannot be merged any further.
  static const int maxLevel = 8;

  /// Chain this item belongs to (for example `renaissance`).
  final String chainId;

  /// Level inside the chain, from [minLevel] to [maxLevel].
  final int level;

  /// Whether this item is at the top of its chain.
  bool get isMaxLevel => level >= maxLevel;

  /// The item a merge of two of these produces, or null at [maxLevel].
  MergeItem? get next =>
      isMaxLevel ? null : MergeItem(chainId: chainId, level: level + 1);

  /// Whether [other] can merge with this item.
  bool canMergeWith(MergeItem other) =>
      !isMaxLevel && other.chainId == chainId && other.level == level;

  @override
  bool operator ==(Object other) =>
      other is MergeItem && other.chainId == chainId && other.level == level;

  @override
  int get hashCode => Object.hash(chainId, level);

  @override
  String toString() => 'MergeItem($chainId, $level)';
}
