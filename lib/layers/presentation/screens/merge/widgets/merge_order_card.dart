import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_item_tile.dart';
import 'package:lume_design_system/atoms/merge/merge_tokens.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;

/// One item an order asks for, and how much of it the player has.
@immutable
class MergeOrderRequirement {
  const MergeOrderRequirement({
    required this.chain,
    required this.level,
    required this.have,
    required this.need,
  });

  /// Catalog chain of the item, for example `renaissance`.
  final String chain;

  /// Item level, from [AppMerge.minLevel] to [AppMerge.maxLevel].
  final int level;

  /// How many of this item are on the board.
  final int have;

  /// How many the order asks for.
  final int need;

  /// Whether the board holds enough of this item.
  bool get done => have >= need;

  /// `have/need`, with [have] capped at [need]: extra items do not show.
  String get progress => '${have > need ? need : have}/$need';
}

/// What a [MergeOrderCard] shows. The caller builds it from the order and the
/// board.
@immutable
class MergeOrderCardUi {
  const MergeOrderCardUi({
    required this.id,
    required this.character,
    required this.text,
    required this.requirements,
    required this.coinReward,
  });

  final String id;

  /// Name of the character who asks.
  final String character;

  /// What the character says. Long text is cut after a few lines.
  final String text;

  final List<MergeOrderRequirement> requirements;

  final int coinReward;

  /// Whether every requirement is met, so the order can be delivered.
  bool get isReady =>
      requirements.isNotEmpty && requirements.every((r) => r.done);
}

/// One open order: who asks, what they say, the items with their progress,
/// the coin reward and, when every item is on the board, a ready state.
///
/// Bloc-free: it takes the data and [onTap] only. Delivering is decided by the
/// caller. Colors come from the theme and the Merge tokens.
class MergeOrderCard extends StatelessWidget {
  const MergeOrderCard({super.key, required this.order, this.onTap});

  final MergeOrderCardUi order;

  /// Starts the delivery.
  final VoidCallback? onTap;

  /// Lines of the order text before it is cut.
  static const int textMaxLines = 3;

  static const double _itemSize = AppSizes.iconXl;
  static const double _avatarSize = AppSizes.iconM;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ready = order.isReady;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.m),
      side: BorderSide(
        color: ready ? scheme.primary : scheme.outlineVariant,
        width: ready ? AppMerge.borderThick : AppMerge.borderThin,
      ),
    );

    return Semantics(
      label: '${order.character}. ${order.text}',
      hint: ready ? mergeOrderReady : mergeOrderInProgress,
      button: true,
      enabled: onTap != null,
      child: ExcludeSemantics(
        child: Material(
          color: ready
              ? scheme.primaryContainer
              : scheme.surfaceContainerLowest,
          shape: shape,
          child: InkWell(
            onTap: onTap,
            customBorder: shape,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSizes.touchComfort,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacings.s),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _Avatar(name: order.character, size: _avatarSize),
                        const SizedBox(width: AppSpacings.xs),
                        Expanded(
                          child: Text(
                            order.character,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: typ.labelM.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacings.xs),
                    Text(
                      order.text,
                      maxLines: textMaxLines,
                      overflow: TextOverflow.ellipsis,
                      style: typ.labelS.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacings.s),
                    Wrap(
                      spacing: AppSpacings.xs,
                      runSpacing: AppSpacings.xs,
                      children: [
                        for (final requirement in order.requirements)
                          _Requirement(
                            requirement: requirement,
                            size: _itemSize,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacings.s),
                    Row(
                      children: [
                        Icon(
                          Icons.monetization_on_rounded,
                          size: AppSizes.iconXs,
                          color: scheme.tertiary,
                        ),
                        const SizedBox(width: AppSpacings.xs),
                        Text(
                          '${order.coinReward}',
                          style: typ.labelM.copyWith(color: scheme.onSurface),
                        ),
                        const Spacer(),
                        if (ready)
                          Icon(
                            Icons.check_circle_rounded,
                            size: AppSizes.iconS,
                            color: scheme.primary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.size});

  final String name;
  final double size;

  String get _initial {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        _initial,
        textScaler: TextScaler.noScaling,
        style: typ.tagS.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

class _Requirement extends StatelessWidget {
  const _Requirement({required this.requirement, required this.size});

  final MergeOrderRequirement requirement;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: size,
          child: MergeItemTile(
            chain: requirement.chain,
            level: requirement.level,
          ),
        ),
        const SizedBox(width: AppSpacings.xs2),
        Text(
          requirement.progress,
          style: typ.tagS.copyWith(
            color: requirement.done ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
