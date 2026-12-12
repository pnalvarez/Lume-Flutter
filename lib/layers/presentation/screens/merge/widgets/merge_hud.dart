import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/molecules/buttons/lume_icon_button.dart';
import 'package:lume_design_system/molecules/chips/stat_chip.dart';

/// The header of the Merge board: the energy chip, the coins chip and the
/// recharge button.
///
/// Bloc-free: it takes the two amounts, the energy cap and [onRechargePressed]
/// only. Earned energy may be above [energyCap], so [energy] is a plain int
/// and not a `MergeEnergy`, which cannot go over its maximum. When [energy] is
/// zero the energy icon turns to the error color and the recharge button is
/// filled instead of outlined, so the way out is the loudest thing on the
/// header. The chips wrap onto a second line instead of overflowing when the
/// numbers are large.
class MergeHud extends StatelessWidget {
  const MergeHud({
    super.key,
    required this.energy,
    required this.coins,
    this.energyCap = defaultEnergyCap,
    this.onRechargePressed,
  });

  /// Energy cap of the MVP: the chip reads `energy / 100`.
  static const int defaultEnergyCap = 100;

  /// Energy the player has now. May be above [energyCap].
  final int energy;

  /// Coins the player has.
  final int coins;

  /// The value shown after the energy, as in `120 / 100`.
  final int energyCap;

  /// Opens the recharge checklist. Null shows the button disabled.
  final VoidCallback? onRechargePressed;

  /// Whether there is no energy left to spawn with.
  bool get energyEmpty => energy <= 0;

  /// Whether the energy is above the cap.
  bool get energyOverCap => energy > energyCap;

  /// [value] with a dot between thousands (`12.345`), so large numbers stay
  /// readable. A negative value shows as zero: neither amount can go below it.
  static String formatAmount(int value) {
    final digits = (value < 0 ? 0 : value).toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Wrap(
            spacing: AppSpacings.s,
            runSpacing: AppSpacings.s,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatChip(
                icon: Icons.bolt_rounded,
                label: mergeHudEnergy,
                value: formatAmount(energy),
                cap: formatAmount(energyCap),
                iconColor: energyEmpty ? scheme.error : scheme.primary,
              ),
              StatChip(
                icon: Icons.monetization_on_rounded,
                label: mergeHudCoins,
                value: formatAmount(coins),
                iconColor: scheme.tertiary,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacings.s),
        LumeIconButton(
          icon: Icons.battery_charging_full_rounded,
          tooltip: mergeHudRecharge,
          variant: energyEmpty
              ? LumeIconButtonVariant.filled
              : LumeIconButtonVariant.outline,
          onPressed: onRechargePressed,
        ),
      ],
    );
  }
}
