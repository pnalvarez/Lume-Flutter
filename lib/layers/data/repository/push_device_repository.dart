import 'package:injectable/injectable.dart';
import 'package:lume/layers/data/datasource/push_device_data_source.dart';
import 'package:lume/layers/domain/models/push/notification_permission.dart';
import 'package:lume/layers/domain/repository/push_device_repository.dart';

@LazySingleton(as: IPushDeviceRepository)
final class PushDeviceRepository implements IPushDeviceRepository {
  PushDeviceRepository(this._dataSource);

  final IPushDeviceDataSource _dataSource;

  @override
  Future<bool> requestPermission() => _dataSource.requestPermission();

  @override
  Future<NotificationPermission> permission() => _dataSource.permission();

  @override
  Future<bool> isTeaserEnabled() => _dataSource.isTeaserEnabled();

  @override
  Future<void> setTeaserEnabled(bool enabled) =>
      _dataSource.setTeaserEnabled(enabled);

  @override
  Future<void> openNotificationSettings() =>
      _dataSource.openNotificationSettings();

  @override
  Future<bool> registerCurrentDevice() => _dataSource.register();

  @override
  Future<void> unregisterCurrentDevice() => _dataSource.unregister();

  @override
  void cancelSignOut() => _dataSource.cancelSignOut();

  @override
  Stream<void> watchTokenRefresh() => _dataSource.watchTokenRefresh();

  @override
  Stream<int?> watchNotificationTaps() => _dataSource.watchNotificationTaps();

  @override
  Stream<int?> watchForegroundPushes() => _dataSource.watchForegroundPushes();
}
