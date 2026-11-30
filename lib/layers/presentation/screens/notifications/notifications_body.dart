import 'package:flutter/material.dart';
import 'package:lume/common/strings/curiosity_strings.dart';
import 'package:lume/common/strings/settings_strings.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_state.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/organisms/list_item/list_item.dart';
import 'package:lume_design_system/organisms/navigation/page_header.dart';

/// Notifications settings chrome. No Bloc, router, or GetIt — safe for
/// Widgetbook.
class NotificationsBody extends StatelessWidget {
  const NotificationsBody({
    super.key,
    required this.state,
    required this.onBack,
    required this.onCuriosityToggled,
    required this.onOpenSettingsPressed,
  });

  final NotificationsState state;
  final VoidCallback onBack;
  final ValueChanged<bool> onCuriosityToggled;
  final VoidCallback onOpenSettingsPressed;

  static const double _maxWidth = 480;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: PageHeader(
        title: notificationsTitle,
        onBack: onBack,
        titleLayout: PageHeaderTitleLayout.stacked,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacings.xl2,
                AppSpacings.l,
                AppSpacings.xl2,
                AppSpacings.l,
              ),
              children: [
                if (state.showCuriosityCell)
                  ListItem(
                    isExpanded: true,
                    input: TitleDescriptionTrailingInput(
                      title: curiosityTeaserToggleTitle,
                      description: curiosityTeaserToggleSubtitle,
                      trailing: Switch(
                        value: state.curiosityOn,
                        onChanged: state.canToggle ? onCuriosityToggled : null,
                      ),
                      note: state.blockedBySystem
                          ? curiosityTeaserBlockedBody
                          : null,
                      actionLabel: state.blockedBySystem
                          ? curiosityTeaserOpenSettings
                          : null,
                      onAction: onOpenSettingsPressed,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
