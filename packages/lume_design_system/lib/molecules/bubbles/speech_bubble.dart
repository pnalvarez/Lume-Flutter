import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/sizes.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;

/// Speaker avatar beside a bubble with [message].
///
/// The avatar is supplied by the caller (for example the app's brand mark),
/// so the design system carries no mascot art of its own.
///
/// ```dart
/// SpeechBubble(
///   avatar: LumeLogo(size: AppSizes.avatarM),
///   message: 'Merge two items to make a new one!',
/// )
/// ```
class SpeechBubble extends StatelessWidget {
  /// Avatar shown at the start of the row.
  final Widget avatar;

  final String message;

  const SpeechBubble({super.key, required this.avatar, required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: AppSizes.avatarM,
          height: AppSizes.avatarM,
          child: avatar,
        ),
        const SizedBox(width: AppSpacings.s),
        Flexible(
          child: Container(
            padding: const EdgeInsets.all(AppSpacings.m),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              border: Border.all(color: cs.outline),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(AppRadius.m),
                topRight: Radius.circular(AppRadius.m),
                bottomRight: Radius.circular(AppRadius.m),
                bottomLeft: Radius.circular(AppRadius.xs),
              ),
            ),
            child: Text(
              message,
              style: typ.body3Medium.copyWith(color: cs.onSurface),
            ),
          ),
        ),
      ],
    );
  }
}
