/// The Merge surface a `merge_to_trail` / `merge_to_game` exit started from.
enum MergeExitOrigin {
  rechargeChecklist('recharge_checklist'),
  discovery('discovery'),
  board('board');

  const MergeExitOrigin(this.wireValue);

  final String wireValue;
}
