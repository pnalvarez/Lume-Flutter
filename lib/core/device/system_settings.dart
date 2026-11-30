import 'package:app_settings/app_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

/// Opens the OS settings screens the app cannot change itself.
abstract interface class ISystemSettings {
  /// Opens this app's notification settings (where a denied permission can be
  /// turned back on).
  Future<void> openNotificationSettings();
}

@LazySingleton(as: ISystemSettings)
final class SystemSettings implements ISystemSettings {
  @override
  Future<void> openNotificationSettings() async {
    try {
      await AppSettings.openAppSettings(type: AppSettingsType.notification);
    } on Object catch (error, stack) {
      debugPrint('Opening notification settings failed: $error\n$stack');
    }
  }
}
