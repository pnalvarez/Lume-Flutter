import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/repository/push_device_repository.dart';

/// Turns the daily teaser notification on or off and returns the resulting
/// toggle state.
///
/// Turning it on may show the OS permission prompt (when never asked) and
/// registers this device. If the OS denies it, the result is
/// [DailyTeaserStatus.blockedBySystem].
abstract interface class ISetDailyTeaserEnabled {
  Future<DailyTeaserStatus> call({required bool enabled});
}

@Injectable(as: ISetDailyTeaserEnabled)
class SetDailyTeaserEnabled implements ISetDailyTeaserEnabled {
  SetDailyTeaserEnabled(this._repository);

  final IPushDeviceRepository _repository;

  @override
  Future<DailyTeaserStatus> call({required bool enabled}) async {
    var permission = await _repository.permission();
    if (permission == NotificationPermission.unsupported) {
      return DailyTeaserStatus.unsupported;
    }
    if (!enabled) {
      if (permission == NotificationPermission.granted) {
        await _repository.setTeaserEnabled(false);
      }
      return permission == NotificationPermission.denied
          ? DailyTeaserStatus.blockedBySystem
          : DailyTeaserStatus.disabled;
    }
    if (permission == NotificationPermission.notDetermined) {
      await _repository.requestPermission();
      permission = await _repository.permission();
    }
    if (permission != NotificationPermission.granted) {
      return permission == NotificationPermission.denied
          ? DailyTeaserStatus.blockedBySystem
          : DailyTeaserStatus.disabled;
    }
    if (!await _repository.registerCurrentDevice()) {
      return DailyTeaserStatus.disabled;
    }
    await _repository.setTeaserEnabled(true);
    return DailyTeaserStatus.enabled;
  }
}
