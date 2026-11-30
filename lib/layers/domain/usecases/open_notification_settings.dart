import 'package:injectable/injectable.dart';
import 'package:lume/layers/domain/repository/push_device_repository.dart';

/// Opens the OS notification settings for this app.
abstract interface class IOpenNotificationSettings {
  Future<void> call();
}

@Injectable(as: IOpenNotificationSettings)
class OpenNotificationSettings implements IOpenNotificationSettings {
  OpenNotificationSettings(this._repository);

  final IPushDeviceRepository _repository;

  @override
  Future<void> call() => _repository.openNotificationSettings();
}
