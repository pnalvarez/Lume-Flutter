import 'package:flutter/material.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_body.dart';
import 'package:lume/layers/presentation/screens/notifications/notifications_state.dart';
import 'package:lume/layers/presentation/screens/settings/settings_body.dart';
import 'package:lume/layers/presentation/screens/settings/settings_state.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

void _noop() {}

void _noopToggle(bool _) {}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Settings',
  name: 'Default',
  type: SettingsBody,
)
Widget settingsBodyDefault(BuildContext context) {
  return SettingsBody(
    state: const SettingsState(),
    onBack: _noop,
    onPersonalInfoPressed: _noop,
    onNotificationsPressed: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Settings',
  name: 'Notifications hidden',
  type: SettingsBody,
)
Widget settingsBodyNoNotifications(BuildContext context) {
  return SettingsBody(
    state: const SettingsState(showNotifications: false),
    onBack: _noop,
    onPersonalInfoPressed: _noop,
    onNotificationsPressed: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Notifications',
  name: 'Curiosity off',
  type: NotificationsBody,
)
Widget notificationsBodyOff(BuildContext context) {
  return NotificationsBody(
    state: const NotificationsState(teaser: DailyTeaserStatus.disabled),
    onBack: _noop,
    onCuriosityToggled: _noopToggle,
    onOpenSettingsPressed: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Notifications',
  name: 'Curiosity on',
  type: NotificationsBody,
)
Widget notificationsBodyOn(BuildContext context) {
  return NotificationsBody(
    state: const NotificationsState(teaser: DailyTeaserStatus.enabled),
    onBack: _noop,
    onCuriosityToggled: _noopToggle,
    onOpenSettingsPressed: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Notifications',
  name: 'Blocked by system',
  type: NotificationsBody,
)
Widget notificationsBodyBlocked(BuildContext context) {
  return NotificationsBody(
    state: const NotificationsState(teaser: DailyTeaserStatus.blockedBySystem),
    onBack: _noop,
    onCuriosityToggled: _noopToggle,
    onOpenSettingsPressed: _noop,
  );
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Notifications',
  name: 'Empty (loading or feature off)',
  type: NotificationsBody,
)
Widget notificationsBodyEmpty(BuildContext context) {
  return NotificationsBody(
    state: const NotificationsState(),
    onBack: _noop,
    onCuriosityToggled: _noopToggle,
    onOpenSettingsPressed: _noop,
  );
}
