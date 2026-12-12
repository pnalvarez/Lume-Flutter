import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/colors/colors.dart';
import 'package:lume_design_system/molecules/badges/amount_badge.dart';

/// What a reward pays out.
enum RewardKind { energy, coins }

/// Pill showing a reward amount, tinted by [kind].
///
/// The caller provides the amount text (for example `'+5'`); no unit copy is
/// baked in.
///
/// ```dart
/// RewardBadge(kind: RewardKind.coins, amount: '+25')
/// ```
class RewardBadge extends StatelessWidget {
  final RewardKind kind;

  /// Amount text, already formatted by the caller.
  final String amount;

  const RewardBadge({super.key, required this.kind, required this.amount});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isEnergy = kind == RewardKind.energy;

    return AmountBadge(
      text: amount,
      icon: isEnergy ? Icons.bolt_rounded : Icons.monetization_on_rounded,
      accentColor: isEnergy ? cs.primary : AppColors.Extra.amber,
    );
  }
}
