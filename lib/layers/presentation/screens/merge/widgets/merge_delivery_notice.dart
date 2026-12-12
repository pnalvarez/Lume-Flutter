import 'package:flutter/material.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/buttons/lume_icon_button.dart';

/// A strip over the Merge board that tells how an order delivery is going: a
/// progress line while it runs, or a problem the player can close.
///
/// Bloc-free: it takes the [message], whether it is a [problem] and
/// [onDismiss]. A problem without [onDismiss] has no close button.
class MergeDeliveryNotice extends StatelessWidget {
  const MergeDeliveryNotice({
    super.key,
    required this.message,
    this.problem = false,
    this.onDismiss,
  });

  final String message;

  /// Whether the message is a problem (error colors, close button) and not
  /// progress (progress line).
  final bool problem;

  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = problem
        ? scheme.errorContainer
        : scheme.surfaceContainerHigh;
    final foreground = problem ? scheme.onErrorContainer : scheme.onSurface;

    return Semantics(
      liveRegion: true,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.m),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!problem) const LinearProgressIndicator(),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacings.m,
                vertical: AppSpacings.s,
              ),
              child: Row(
                children: [
                  if (problem) ...[
                    Icon(
                      Icons.error_outline_rounded,
                      size: AppSizes.iconS,
                      color: foreground,
                    ),
                    const SizedBox(width: AppSpacings.s),
                  ],
                  Expanded(
                    child: Text(
                      message,
                      style: typ.body4Light.copyWith(color: foreground),
                    ),
                  ),
                  if (problem && onDismiss != null)
                    LumeIconButton(
                      icon: Icons.close_rounded,
                      size: LumeIconButtonSize.sm,
                      tooltip: mergeDeliveryDismiss,
                      onPressed: onDismiss,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
