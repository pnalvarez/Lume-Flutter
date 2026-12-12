import 'package:flutter/material.dart';
import 'package:lume_design_system/molecules/badges/amount_badge.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;

/// Row with a leading check, a [title] and an optional [trailing] widget.
///
/// Tap target is at least [AppSizes.touchMin] tall. When [onTap] is null the
/// row is not interactive.
///
/// ```dart
/// ChecklistRow(
///   title: 'Water the plants',
///   done: false,
///   trailing: AmountBadge(text: '+2', icon: Icons.bolt_rounded),
///   onTap: () {},
/// )
/// ```
class ChecklistRow extends StatelessWidget {
  final String title;

  /// Whether the item is completed.
  final bool done;

  /// Shown at the end of the row, for example an [AmountBadge].
  final Widget? trailing;

  final VoidCallback? onTap;

  const ChecklistRow({
    super.key,
    required this.title,
    required this.done,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final titleColor = done ? cs.onSurfaceVariant : cs.onSurface;
    final titleStyle = typ.body3Medium.copyWith(
      color: titleColor,
      decoration: done ? TextDecoration.lineThrough : null,
    );

    return Material(
      color: cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.m),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.m),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.touchMin),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacings.m,
              vertical: AppSpacings.s,
            ),
            child: Row(
              children: [
                Icon(
                  done
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: AppSizes.iconM,
                  color: done ? cs.primary : cs.outline,
                ),
                const SizedBox(width: AppSpacings.m),
                Expanded(child: Text(title, style: titleStyle)),
                if (trailing != null) ...[
                  const SizedBox(width: AppSpacings.s),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
