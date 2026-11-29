import 'package:flutter/material.dart';
import 'package:lume/common/strings/curiosity_strings.dart';
import 'package:lume/layers/presentation/screens/profile/profile_state.dart';
import 'package:lume_design_system/atoms/spacing/radius.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/buttons/lume_button.dart';

/// Settings toggle for the daily curiosity notification. When the OS denied
/// notifications it explains why and links to the system settings.
///
/// No Bloc, router, or GetIt — safe for Widgetbook.
class ProfileTeaserCard extends StatelessWidget {
  const ProfileTeaserCard({
    super.key,
    required this.state,
    required this.onToggled,
    required this.onOpenSettings,
  });

  final ProfileState state;
  final ValueChanged<bool> onToggled;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacings.l),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.l),
        border: Border.all(color: cs.outline.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      curiosityTeaserToggleTitle,
                      style: typ.body3Light.copyWith(color: cs.onSurface),
                    ),
                    const SizedBox(height: AppSpacings.xs),
                    Text(
                      curiosityTeaserToggleSubtitle,
                      style: typ.body4Light.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacings.m),
              Switch(
                value: state.teaserOn,
                onChanged: state.canToggleTeaser ? onToggled : null,
              ),
            ],
          ),
          if (state.teaserBlockedBySystem) ...[
            const SizedBox(height: AppSpacings.m),
            Text(
              curiosityTeaserBlockedBody,
              style: typ.body4Light.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacings.m),
            LumeButton(
              label: curiosityTeaserOpenSettings,
              type: LumeButtonType.outlined,
              onPressed: onOpenSettings,
            ),
          ],
        ],
      ),
    );
  }
}
