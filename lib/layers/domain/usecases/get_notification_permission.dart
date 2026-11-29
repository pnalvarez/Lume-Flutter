import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/repository/push_device_repository.dart';

/// Current OS notification permission, without prompting.
abstract interface class IGetNotificationPermission {
  Future<NotificationPermission> call();
}

@Injectable(as: IGetNotificationPermission)
class GetNotificationPermission implements IGetNotificationPermission {
  GetNotificationPermission(this._repository);

  final IPushDeviceRepository _repository;

  @override
  Future<NotificationPermission> call() => _repository.permission();
}
