import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/merge_delivery_state.dart';
import 'package:lume_design_system/atoms/motion/motion.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/bubbles/speech_bubble.dart';
import 'package:lume_design_system/organisms/dialogs/lume_dialog.dart';

/// Shows [MergeDeliveryDialog] and completes when it is closed, by the button
/// or by tapping outside.
Future<void> showMergeDeliveryDialog(
  BuildContext context,
  MergeDeliveryReaction reaction,
) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (ctx) => MergeDeliveryDialog(
      reaction: reaction,
      onClose: () => Navigator.of(ctx).pop(),
    ),
  );
}

/// What the player sees after a delivery: the character's short line, the
/// coins earned (counted up) and the curiosity about the delivered item.
///
/// Bloc-free: it takes the [reaction] and [onClose] only.
class MergeDeliveryDialog extends StatelessWidget {
  const MergeDeliveryDialog({
    super.key,
    required this.reaction,
    required this.onClose,
  });

  final MergeDeliveryReaction reaction;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final curiosity = reaction.curiosity;

    return CelebrationDialog(
      hero: _Hero(reaction: reaction),
      title: mergeDeliveryTitle,
      subtitle: curiosity == null
          ? null
          : '$mergeDeliveryCuriosityTitle $curiosity',
      actionLabel: mergeDeliveryContinue,
      onAction: onClose,
      onClose: onClose,
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.reaction});

  final MergeDeliveryReaction reaction;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SpeechBubble(
          avatar: _Avatar(name: reaction.character),
          message: reaction.line,
        ),
        const SizedBox(height: AppSpacings.l),
        MergeCoinReward(coins: reaction.coinsAwarded),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  String get _initial {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        _initial,
        textScaler: TextScaler.noScaling,
        style: typ.labelM.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

/// The coins of a delivery: a coin that pops in while the amount counts up
/// from zero.
class MergeCoinReward extends StatelessWidget {
  const MergeCoinReward({super.key, required this.coins});

  final int coins;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      label: '$mergeDeliveryCoinsLabel: $coins',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: AppMotion.xSlow,
        curve: AppMotion.spring,
        builder: (context, value, _) {
          final shown = (coins * value.clamp(0.0, 1.0)).round();
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.scale(
                scale: value,
                child: Icon(
                  Icons.monetization_on_rounded,
                  size: AppSizes.iconL,
                  color: scheme.tertiary,
                ),
              ),
              const SizedBox(width: AppSpacings.s),
              Text(
                '+$shown',
                style: typ.headlineXs.copyWith(color: scheme.onSurface),
              ),
            ],
          );
        },
      ),
    );
  }
}
