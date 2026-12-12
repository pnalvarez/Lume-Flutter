/// A source of level-1 items (for example the Easel or the Globe).
class MergeGenerator {
  const MergeGenerator({
    required this.id,
    required this.name,
    required this.chainIds,
  });

  final String id;
  final String name;

  /// Chains this generator can spawn level-1 items for.
  final List<String> chainIds;

  /// Whether this generator can spawn items of [chainId].
  bool spawns(String chainId) => chainIds.contains(chainId);

  @override
  bool operator ==(Object other) =>
      other is MergeGenerator &&
      other.id == id &&
      other.name == name &&
      _sameChains(other.chainIds);

  bool _sameChains(List<String> other) {
    if (other.length != chainIds.length) return false;
    for (var i = 0; i < chainIds.length; i++) {
      if (other[i] != chainIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(id, name, Object.hashAll(chainIds));
}
