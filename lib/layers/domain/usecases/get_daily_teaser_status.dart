import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/repository/push_device_repository.dart';

/// State of the Settings toggle for the daily teaser notification.
abstract interface class IGetDailyTeaserStatus {
  Future<DailyTeaserStatus> call();
}

@Injectable(as: IGetDailyTeaserStatus)
class GetDailyTeaserStatus implements IGetDailyTeaserStatus {
  GetDailyTeaserStatus(this._repository);

  final IPushDeviceRepository _repository;

  @override
  Future<DailyTeaserStatus> call() async {
    final permission = await _repository.permission();
    return switch (permission) {
      NotificationPermission.unsupported => DailyTeaserStatus.unsupported,
      NotificationPermission.denied => DailyTeaserStatus.blockedBySystem,
      NotificationPermission.notDetermined => DailyTeaserStatus.disabled,
      NotificationPermission.granted =>
        await _repository.isTeaserEnabled()
            ? DailyTeaserStatus.enabled
            : DailyTeaserStatus.disabled,
    };
  }
}
